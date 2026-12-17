import AppKit
import Foundation

@MainActor
public final class SaveDestinationManager: ObservableObject {
    public static let bookmarkStorageKey = "stelrim.save.folder.bookmark.v1"
    public static let displayNameStorageKey = "stelrim.save.folder.display.v1"

    @Published public private(set) var displayFolderName: String
    @Published public private(set) var isCustomFolder: Bool
    @Published public private(set) var lastErrorMessage: String?

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let savedName = userDefaults.string(forKey: Self.displayNameStorageKey),
           userDefaults.data(forKey: Self.bookmarkStorageKey) != nil {
            self.displayFolderName = savedName
            self.isCustomFolder = true
        } else {
            self.displayFolderName = "Documents/Stelrim"
            self.isCustomFolder = false
        }
    }

    /// Default save directory inside the user's Documents folder (`Documents/Stelrim`).
    public static func defaultDocumentsStelrimURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Documents", isDirectory: true)
        return docs.appendingPathComponent("Stelrim", isDirectory: true)
    }

    public func chooseSaveFolder() {
        let panel = NSOpenPanel()
        panel.title = "Choose Folder for Recorded Videos (Local, iCloud Drive, Google Drive, Dropbox, OneDrive)"
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Select Folder"

        guard panel.runModal() == .OK, let selectedURL = panel.url else { return }

        do {
            let bookmark = try selectedURL.bookmarkData(
                options: .withSecurityScope,
                includingResourceValuesForKeys: nil,
                relativeTo: nil
            )
            userDefaults.set(bookmark, forKey: Self.bookmarkStorageKey)
            let label = Self.friendlyDisplayName(for: selectedURL)
            userDefaults.set(label, forKey: Self.displayNameStorageKey)
            displayFolderName = label
            isCustomFolder = true
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Could not remember selected folder: \(error.localizedDescription)"
        }
    }

    public func resetToDefaultDocumentsFolder() {
        userDefaults.removeObject(forKey: Self.bookmarkStorageKey)
        userDefaults.removeObject(forKey: Self.displayNameStorageKey)
        displayFolderName = "Documents/Stelrim"
        isCustomFolder = false
        lastErrorMessage = nil
    }

    /// Moves a finalized recording into the user's selected folder (or `Documents/Stelrim` by default).
    public func saveFinalizedFile(from tempURL: URL, fileName: String) throws -> URL {
        if let bookmarkData = userDefaults.data(forKey: Self.bookmarkStorageKey) {
            var isStale = false
            let resolvedURL = try URL(
                resolvingBookmarkData: bookmarkData,
                options: .withSecurityScope,
                relativeTo: nil,
                bookmarkDataIsStale: &isStale
            )
            let accessed = resolvedURL.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    resolvedURL.stopAccessingSecurityScopedResource()
                }
            }

            if isStale,
               let refreshed = try? resolvedURL.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) {
                userDefaults.set(refreshed, forKey: Self.bookmarkStorageKey)
            }

            try FileManager.default.createDirectory(at: resolvedURL, withIntermediateDirectories: true)
            let destinationURL = resolvedURL.appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: destinationURL.path) {
                try FileManager.default.removeItem(at: destinationURL)
            }
            try FileManager.default.moveItem(at: tempURL, to: destinationURL)
            return destinationURL
        }

        // Default: Documents/Stelrim (automatically created)
        let defaultDir = Self.defaultDocumentsStelrimURL()
        try FileManager.default.createDirectory(at: defaultDir, withIntermediateDirectories: true)
        let destinationURL = defaultDir.appendingPathComponent(fileName)
        if FileManager.default.fileExists(atPath: destinationURL.path) {
            try FileManager.default.removeItem(at: destinationURL)
        }
        try FileManager.default.moveItem(at: tempURL, to: destinationURL)
        return destinationURL
    }

    public func revealInFinder(_ url: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    private static func friendlyDisplayName(for url: URL) -> String {
        let components = url.pathComponents.suffix(2)
        return components.joined(separator: "/")
    }
}

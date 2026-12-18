import AppKit
import Foundation

@MainActor
public final class SaveDestinationManager: ObservableObject {
    public static let bookmarkStorageKey = "stelrim.save.folder.bookmark.v1"
    public static let displayNameStorageKey = "stelrim.save.folder.display.v1"

    @Published public private(set) var displayFolderName: String
    @Published public private(set) var lastErrorMessage: String?

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let savedName = userDefaults.string(forKey: Self.displayNameStorageKey),
           userDefaults.data(forKey: Self.bookmarkStorageKey) != nil {
            self.displayFolderName = savedName
        } else {
            self.displayFolderName = Self.defaultDisplayName
        }
    }

    /// Honest label for the default folder. Inside the App Sandbox the documents directory is the app
    /// container's `Documents`, not the user's visible `~/Documents`, so the label must say so.
    public static var defaultDisplayName: String {
        defaultDocumentsStelrimURL().path.contains("/Library/Containers/")
            ? "Stelrim App Container › Documents/Stelrim"
            : "Documents/Stelrim"
    }

    /// Default save directory inside Stelrim's sandboxed Documents container (`Documents/Stelrim`).
    public static func defaultDocumentsStelrimURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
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
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "Could not remember selected folder: \(error.localizedDescription)"
        }
    }

    /// Moves a finalized recording into the user's selected folder. If that folder cannot be used
    /// (drive unplugged, cloud folder removed, bookmark revoked) the recording falls back to the default
    /// folder instead of being lost, and `lastErrorMessage` explains what happened.
    public func saveFinalizedFile(from tempURL: URL, fileName: String) throws -> URL {
        guard !fileName.isEmpty,
              fileName != "." && fileName != "..",
              fileName == (fileName as NSString).lastPathComponent,
              !fileName.contains("/"),
              !fileName.contains("\\") else {
            throw CocoaError(.fileWriteInvalidFileName)
        }

        if let bookmarkData = userDefaults.data(forKey: Self.bookmarkStorageKey) {
            do {
                let destinationURL = try saveToBookmarkedFolder(bookmarkData: bookmarkData, tempURL: tempURL, fileName: fileName)
                lastErrorMessage = nil
                return destinationURL
            } catch {
                lastErrorMessage = "Could not save to \(displayFolderName) (\(error.localizedDescription)). The recording was saved to \(Self.defaultDisplayName) instead."
            }
        }

        // Default: Documents/Stelrim (automatically created)
        return try Self.moveWithoutOverwriting(tempURL, into: Self.defaultDocumentsStelrimURL(), fileName: fileName)
    }

    private func saveToBookmarkedFolder(bookmarkData: Data, tempURL: URL, fileName: String) throws -> URL {
        var isStale = false
        let resolvedURL = try URL(
            resolvingBookmarkData: bookmarkData,
            options: .withSecurityScope,
            relativeTo: nil,
            bookmarkDataIsStale: &isStale
        )
        guard resolvedURL.startAccessingSecurityScopedResource() else {
            throw CocoaError(.fileWriteNoPermission)
        }
        defer { resolvedURL.stopAccessingSecurityScopedResource() }

        if isStale,
           let refreshed = try? resolvedURL.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil) {
            userDefaults.set(refreshed, forKey: Self.bookmarkStorageKey)
        }

        return try Self.moveWithoutOverwriting(tempURL, into: resolvedURL, fileName: fileName)
    }

    /// Returns a URL inside `directory` that does not exist yet, appending `-2`, `-3`, … when needed,
    /// so an existing file in the user's folder is never deleted or replaced.
    public static func uniqueDestinationURL(in directory: URL, fileName: String) -> URL {
        let fileManager = FileManager.default
        let candidate = directory.appendingPathComponent(fileName)
        guard fileManager.fileExists(atPath: candidate.path) else { return candidate }

        let base = (fileName as NSString).deletingPathExtension
        let ext = (fileName as NSString).pathExtension
        var index = 2
        while true {
            let name = ext.isEmpty ? "\(base)-\(index)" : "\(base)-\(index).\(ext)"
            let next = directory.appendingPathComponent(name)
            if !fileManager.fileExists(atPath: next.path) {
                return next
            }
            index += 1
        }
    }

    private static func moveWithoutOverwriting(_ tempURL: URL, into directory: URL, fileName: String) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let destinationURL = uniqueDestinationURL(in: directory, fileName: fileName)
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

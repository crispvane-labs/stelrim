import Foundation

@MainActor
public final class ShortsLibraryStore: ObservableObject {
    public static let storageKey = "stelrim.local.library.index.v1"

    @Published public private(set) var items: [ShortsLibraryItem] = []

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        load()
    }

    public func recordSavedShort(
        fileName: String,
        settings: VideoRecordingSettings
    ) {
        let item = ShortsLibraryItem(
            fileName: fileName,
            resolution: settings.resolution.rawValue,
            fps: settings.frameRate.rawValue,
            codec: settings.codec.rawValue
        )
        items.insert(item, at: 0)
        persist()
    }

    public func updateCaptions(
        forFileName fileName: String,
        languageCode: String,
        captionTheme: CaptionColorScheme?,
        segments: [CaptionSegment]
    ) {
        let joinedTranscript = segments.map(\.text).joined(separator: " ")
        if let index = items.firstIndex(where: { $0.fileName == fileName }) {
            items[index].languageCode = languageCode
            if let captionTheme {
                items[index].captionTheme = captionTheme.rawValue
            }
            items[index].transcriptText = joinedTranscript
        } else {
            let item = ShortsLibraryItem(
                fileName: fileName,
                resolution: VideoResolutionPreset.p1080.rawValue,
                fps: VideoFrameRate.fps30.rawValue,
                codec: VideoCodecOption.h264.rawValue,
                languageCode: languageCode,
                captionTheme: captionTheme?.rawValue,
                transcriptText: joinedTranscript
            )
            items.insert(item, at: 0)
        }
        persist()
    }

    public func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
        persist()
    }

    public func clearAll() {
        items.removeAll()
        persist()
    }

    public func search(query: String) -> [ShortsLibraryItem] {
        BooleanSearchEngine.filter(items, query: query)
    }

    private func load() {
        if let data = userDefaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([ShortsLibraryItem].self, from: data) {
            items = decoded
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            userDefaults.set(data, forKey: Self.storageKey)
        }
    }
}

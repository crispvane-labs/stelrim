import Foundation

public struct ShortsLibraryItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var fileName: String
    public var createdDateISO: String
    public var resolution: String
    public var fps: Int
    public var codec: String
    public var languageCode: String
    public var captionTheme: String?
    public var transcriptText: String

    public init(
        id: UUID = UUID(),
        fileName: String,
        createdDateISO: String = ShortsLibraryItem.todayISO(),
        resolution: String,
        fps: Int,
        codec: String,
        languageCode: String = "auto",
        captionTheme: String? = nil,
        transcriptText: String = ""
    ) {
        self.id = id
        self.fileName = fileName
        self.createdDateISO = createdDateISO
        self.resolution = resolution
        self.fps = fps
        self.codec = codec
        self.languageCode = languageCode
        self.captionTheme = captionTheme
        self.transcriptText = transcriptText
    }

    public var searchableTextLowercased: String {
        "\(fileName) \(transcriptText)".lowercased()
    }

    public static func todayISO() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        formatter.locale = Locale(identifier: "en_US_POSIX")
        return formatter.string(from: Date())
    }
}

import Foundation

public enum CaptionLanguageOption: String, CaseIterable, Identifiable, Codable, Sendable {
    case autoDetect = "auto"
    case english = "en"
    case mandarin = "zh"
    case korean = "ko"
    case japanese = "ja"
    case spanish = "es"
    case french = "fr"
    case german = "de"
    case hindi = "hi"
    case arabic = "ar"
    case portuguese = "pt"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .autoDetect: return "Auto-Detect Language"
        case .english: return "English"
        case .mandarin: return "Mandarin Chinese (中文)"
        case .korean: return "Korean (한국어)"
        case .japanese: return "Japanese (日本語)"
        case .spanish: return "Spanish (Español)"
        case .french: return "French (Français)"
        case .german: return "German (Deutsch)"
        case .hindi: return "Hindi (हिन्दी)"
        case .arabic: return "Arabic (العربية)"
        case .portuguese: return "Portuguese (Português)"
        }
    }

    public var isoCode: String? {
        self == .autoDetect ? nil : rawValue
    }
}

public struct CaptionSegment: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let startSeconds: TimeInterval
    public let endSeconds: TimeInterval
    public let text: String

    public init(
        id: UUID = UUID(),
        startSeconds: TimeInterval,
        endSeconds: TimeInterval,
        text: String
    ) {
        self.id = id
        self.startSeconds = startSeconds
        self.endSeconds = endSeconds
        self.text = text
    }
}

public struct CaptionAttemptLog: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let priorityIndex: Int
    public let providerName: String
    public let tierName: String
    public let succeeded: Bool
    public let message: String

    public init(
        id: UUID = UUID(),
        priorityIndex: Int,
        providerName: String,
        tierName: String,
        succeeded: Bool,
        message: String
    ) {
        self.id = id
        self.priorityIndex = priorityIndex
        self.providerName = providerName
        self.tierName = tierName
        self.succeeded = succeeded
        self.message = message
    }
}

public struct CaptionGenerationResult: Equatable, Sendable {
    public let segments: [CaptionSegment]
    public let usedProviderName: String
    public let usedTierName: String
    public let attemptLogs: [CaptionAttemptLog]

    public init(
        segments: [CaptionSegment],
        usedProviderName: String,
        usedTierName: String,
        attemptLogs: [CaptionAttemptLog]
    ) {
        self.segments = segments
        self.usedProviderName = usedProviderName
        self.usedTierName = usedTierName
        self.attemptLogs = attemptLogs
    }
}

public enum CaptionSanitizer {
    public static let maxSegmentCharacters = 160

    /// Strips control characters, normalizes whitespace, and bounds caption length against prompt injection.
    public static func sanitizeText(_ raw: String) -> String {
        let filteredScalars = raw.unicodeScalars.map { scalar -> Character in
            if CharacterSet.controlCharacters.contains(scalar) {
                return " "
            }
            return Character(scalar)
        }
        let collapsed = String(filteredScalars)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)

        if collapsed.count > maxSegmentCharacters {
            return String(collapsed.prefix(maxSegmentCharacters)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return collapsed
    }

    public static func sanitizeSegments(_ rawSegments: [CaptionSegment]) -> [CaptionSegment] {
        rawSegments.compactMap { seg in
            let cleanText = sanitizeText(seg.text)
            guard !cleanText.isEmpty else { return nil }
            let start = max(0, seg.startSeconds.isFinite ? seg.startSeconds : 0)
            let rawEnd = seg.endSeconds.isFinite ? seg.endSeconds : start + 1.5
            let end = max(start + 0.1, rawEnd)
            return CaptionSegment(id: seg.id, startSeconds: start, endSeconds: end, text: cleanText)
        }
        .sorted { $0.startSeconds < $1.startSeconds }
    }

    /// Defense-in-depth secret redaction for any diagnostic log message.
    public static func redactSecret(_ secret: String, in text: String) -> String {
        guard !secret.isEmpty else { return text }
        return text.replacingOccurrences(of: secret, with: "[REDACTED]")
    }
}

public enum SRTFormatter {
    public static func format(segments: [CaptionSegment]) -> String {
        let clean = CaptionSanitizer.sanitizeSegments(segments)
        return clean.enumerated().map { index, segment in
            let number = index + 1
            let start = formatTimestamp(segment.startSeconds)
            let end = formatTimestamp(segment.endSeconds)
            return "\(number)\n\(start) --> \(end)\n\(segment.text)"
        }
        .joined(separator: "\n\n")
    }

    public static func formatTimestamp(_ seconds: TimeInterval) -> String {
        let clamped = max(0, seconds)
        let totalMilliseconds = Int((clamped * 1000.0).rounded())
        let ms = totalMilliseconds % 1000
        let totalSeconds = totalMilliseconds / 1000
        let s = totalSeconds % 60
        let m = (totalSeconds / 60) % 60
        let h = totalSeconds / 3600
        return String(format: "%02d:%02d:%02d,%03d", h, m, s, ms)
    }
}

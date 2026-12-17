import Foundation

public enum AIProviderKind: String, CaseIterable, Codable, Identifiable, Hashable, Sendable {
    case gemini
    case groq
    case openAI
    case customOpenAICompatible

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .gemini:
            return "Google Gemini API"
        case .groq:
            return "Groq Whisper API"
        case .openAI:
            return "OpenAI Whisper API"
        case .customOpenAICompatible:
            return "Custom OpenAI-Compatible API"
        }
    }

    public var defaultEndpointURL: String {
        switch self {
        case .gemini:
            return "https://generativelanguage.googleapis.com/v1beta"
        case .groq:
            return "https://api.groq.com/openai/v1/audio/transcriptions"
        case .openAI:
            return "https://api.openai.com/v1/audio/transcriptions"
        case .customOpenAICompatible:
            return ""
        }
    }

    /// Explicit third-party AI disclosure text required by Apple App Review Guideline 5.1.2(i).
    public var consentDisclosureText: String {
        switch self {
        case .gemini:
            return "When you generate captions with this key, Stelrim extracts only your narration audio track (never your video) and sends it directly to Google LLC's Gemini API using your API key. Google processes the audio under your Google AI Studio / Cloud account terms. You can revoke this consent or delete your key at any time."
        case .groq:
            return "When you generate captions with this key, Stelrim extracts only your narration audio track (never your video) and sends it directly to Groq, Inc.'s Whisper API using your API key. Groq processes the audio under your Groq account terms. You can revoke this consent or delete your key at any time."
        case .openAI:
            return "When you generate captions with this key, Stelrim extracts only your narration audio track (never your video) and sends it directly to OpenAI, L.L.C.'s Whisper API using your API key. OpenAI processes the audio under your OpenAI API account terms. You can revoke this consent or delete your key at any time."
        case .customOpenAICompatible:
            return "When you generate captions with this key, Stelrim extracts only your narration audio track (never your video) and sends it directly to the custom OpenAI-compatible transcription endpoint URL you entered using your API key. You can revoke this consent or delete your key at any time."
        }
    }
}

public enum AIKeyTier: String, CaseIterable, Codable, Identifiable, Sendable {
    case free
    case paid

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .free: return "Free"
        case .paid: return "Paid"
        }
    }
}

/// Non-secret metadata for an ordered AI API key slot.
/// The actual API secret is stored exclusively in macOS Keychain under `keychainAccountID`.
public struct AIAPIKeyEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var provider: AIProviderKind
    public var tier: AIKeyTier
    public var label: String
    public var customEndpoint: String
    public var hasSavedKey: Bool

    public var keychainAccountID: String {
        "ai-key-\(id.uuidString)"
    }

    public init(
        id: UUID = UUID(),
        provider: AIProviderKind = .gemini,
        tier: AIKeyTier = .free,
        label: String = "",
        customEndpoint: String = "",
        hasSavedKey: Bool = false
    ) {
        self.id = id
        self.provider = provider
        self.tier = tier
        self.label = label
        self.customEndpoint = customEndpoint
        self.hasSavedKey = hasSavedKey
    }
}

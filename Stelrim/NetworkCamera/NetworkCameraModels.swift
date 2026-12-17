import Foundation

public enum NetworkStreamProtocolKind: String, CaseIterable, Codable, Identifiable, Sendable {
    case hlsLocalBridge
    case rtspStream

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .hlsLocalBridge:
            return "Local HLS Bridge (.m3u8)"
        case .rtspStream:
            return "Local RTSP Stream (rtsp://)"
        }
    }
}

public struct NetworkCameraSource: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var streamURLString: String
    public var protocolKind: NetworkStreamProtocolKind

    public init(
        id: UUID = UUID(),
        name: String,
        streamURLString: String,
        protocolKind: NetworkStreamProtocolKind
    ) {
        self.id = id
        self.name = name
        self.streamURLString = streamURLString
        self.protocolKind = protocolKind
    }

    public var sanitizedDisplayURL: String {
        NetworkStreamValidator.sanitizedDisplayString(for: streamURLString)
    }
}

public enum NetworkStreamValidationError: Error, LocalizedError, Equatable, Sendable {
    case emptyURL
    case containsForbiddenCharacters
    case invalidURL
    case unsupportedScheme
    case missingHost
    case nonLocalHTTPRejected

    public var errorDescription: String? {
        switch self {
        case .emptyURL:
            return "Enter a local network camera stream URL."
        case .containsForbiddenCharacters:
            return "Stream URL contains forbidden control or shell characters."
        case .invalidURL:
            return "Invalid stream URL format."
        case .unsupportedScheme:
            return "Only rtsp://, rtsps://, https://, or local LAN http:// stream URLs are permitted."
        case .missingHost:
            return "Stream URL must include a valid host or LAN IP address."
        case .nonLocalHTTPRejected:
            return "Cleartext http:// streams are restricted to local LAN hosts (localhost, .local, 10.x, 192.168.x, 172.16–31.x). Use https:// or rtsps:// for remote endpoints."
        }
    }
}

public enum NetworkStreamValidator {
    private static let forbiddenCharacterSet = CharacterSet(charactersIn: ";|&`$<>\n\r\t ")

    /// Validates a user-entered network camera URL against SSRF, scheme, and shell-injection hazards.
    public static func validate(_ rawInput: String) throws -> (url: URL, protocolKind: NetworkStreamProtocolKind) {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw NetworkStreamValidationError.emptyURL
        }
        guard trimmed.rangeOfCharacter(from: forbiddenCharacterSet) == nil else {
            throw NetworkStreamValidationError.containsForbiddenCharacters
        }
        guard let components = URLComponents(string: trimmed),
              let url = components.url,
              let scheme = components.scheme?.lowercased() else {
            throw NetworkStreamValidationError.invalidURL
        }

        guard ["rtsp", "rtsps", "http", "https"].contains(scheme) else {
            throw NetworkStreamValidationError.unsupportedScheme
        }

        guard let host = components.host?.lowercased(), !host.isEmpty else {
            throw NetworkStreamValidationError.missingHost
        }

        switch scheme {
        case "rtsp", "rtsps":
            return (url, .rtspStream)
        case "https":
            return (url, .hlsLocalBridge)
        case "http":
            guard isLocalLANHost(host) else {
                throw NetworkStreamValidationError.nonLocalHTTPRejected
            }
            return (url, .hlsLocalBridge)
        default:
            throw NetworkStreamValidationError.unsupportedScheme
        }
    }

    public static func isLocalLANHost(_ host: String) -> Bool {
        let lower = host.lowercased()
        if lower == "localhost" || lower == "127.0.0.1" || lower == "::1" || lower.hasSuffix(".local") {
            return true
        }
        let octets = lower.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else {
            return false
        }
        if octets[0] == 10 { return true }
        if octets[0] == 192 && octets[1] == 168 { return true }
        if octets[0] == 172 && (16...31).contains(octets[1]) { return true }
        return false
    }

    public static func extractCredentialsAndSanitize(_ rawURL: String) -> (sanitizedURL: String, credentialPair: String?) {
        guard var components = URLComponents(string: rawURL) else {
            return (rawURL, nil)
        }
        let user = components.user
        let password = components.password
        var pair: String?
        if user != nil || password != nil {
            pair = "\(user ?? ""):\(password ?? "")"
            components.user = nil
            components.password = nil
        }
        return (components.string ?? rawURL, pair)
    }

    /// Strips any embedded user/password credentials before showing URLs in UI or logs.
    public static func sanitizedDisplayString(for rawURL: String) -> String {
        extractCredentialsAndSanitize(rawURL).sanitizedURL
    }
}

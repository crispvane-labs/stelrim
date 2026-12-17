import Foundation

@MainActor
public final class NetworkCameraStore: ObservableObject {
    public static let storageKey = "stelrim.network.cameras.v1"

    @Published public private(set) var cameras: [NetworkCameraSource] = []
    @Published public var activeNetworkCameraID: UUID?

    private let userDefaults: UserDefaults
    private let secretStore: any SecretStoreProtocol

    public init(
        userDefaults: UserDefaults = .standard,
        secretStore: any SecretStoreProtocol = KeychainSecretStore(service: "com.crispvanelabs.stelrim.network-cameras")
    ) {
        self.userDefaults = userDefaults
        self.secretStore = secretStore
        load()
    }

    public var activeCamera: NetworkCameraSource? {
        guard let activeNetworkCameraID else { return nil }
        return cameras.first { $0.id == activeNetworkCameraID }
    }

    @discardableResult
    public func addCamera(name: String, urlString: String) throws -> NetworkCameraSource {
        let validated = try NetworkStreamValidator.validate(urlString)
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let finalName = cleanName.isEmpty ? (validated.url.host ?? "Local Network Camera") : cleanName

        // LOW-01 Hardening: Strip any embedded user:pass@ before persisting URL in UserDefaults;
        // store optional stream credentials strictly in macOS Keychain.
        let (sanitizedURL, credentialPair) = NetworkStreamValidator.extractCredentialsAndSanitize(validated.url.absoluteString)

        let source = NetworkCameraSource(
            name: finalName,
            streamURLString: sanitizedURL,
            protocolKind: validated.protocolKind
        )

        if let credentialPair, !credentialPair.isEmpty {
            try secretStore.saveSecret(credentialPair, forAccount: Self.keychainAccount(for: source.id))
        }

        cameras.append(source)
        persist()
        return source
    }

    public func loadStreamCredential(for cameraID: UUID) -> String? {
        try? secretStore.loadSecret(forAccount: Self.keychainAccount(for: cameraID))
    }

    public func deleteCamera(id: UUID) {
        if activeNetworkCameraID == id {
            activeNetworkCameraID = nil
        }
        try? secretStore.deleteSecret(forAccount: Self.keychainAccount(for: id))
        cameras.removeAll { $0.id == id }
        persist()
    }

    public func clearAll() {
        for cam in cameras {
            try? secretStore.deleteSecret(forAccount: Self.keychainAccount(for: cam.id))
        }
        activeNetworkCameraID = nil
        cameras.removeAll()
        persist()
    }

    public static func keychainAccount(for id: UUID) -> String {
        "netcam-cred-\(id.uuidString)"
    }

    private func load() {
        if let data = userDefaults.data(forKey: Self.storageKey),
           let decoded = try? JSONDecoder().decode([NetworkCameraSource].self, from: data) {
            cameras = decoded
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(cameras) {
            userDefaults.set(data, forKey: Self.storageKey)
        }
    }
}

import Foundation

@MainActor
public final class NetworkCameraStore: ObservableObject {
    public static let storageKey = "stelrim.network.cameras.v1"

    @Published public private(set) var cameras: [NetworkCameraSource] = []
    @Published public var activeNetworkCameraID: UUID?

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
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

        let source = NetworkCameraSource(
            name: finalName,
            streamURLString: validated.url.absoluteString,
            protocolKind: validated.protocolKind
        )
        cameras.append(source)
        persist()
        return source
    }

    public func deleteCamera(id: UUID) {
        if activeNetworkCameraID == id {
            activeNetworkCameraID = nil
        }
        cameras.removeAll { $0.id == id }
        persist()
    }

    public func clearAll() {
        activeNetworkCameraID = nil
        cameras.removeAll()
        persist()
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

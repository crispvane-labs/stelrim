import XCTest
@testable import Stelrim

final class NetworkCameraTests: XCTestCase {
    func testValidatorAcceptsRTSPRTSPSLocalHTTPAndHTTPS() throws {
        let rtsp = try NetworkStreamValidator.validate("rtsp://192.168.1.40:554/stream1")
        XCTAssertEqual(rtsp.protocolKind, .rtspStream)

        let rtsps = try NetworkStreamValidator.validate("rtsps://camera.local:322/live")
        XCTAssertEqual(rtsps.protocolKind, .rtspStream)

        let localHLS = try NetworkStreamValidator.validate("http://192.168.1.50:8080/ring.m3u8")
        XCTAssertEqual(localHLS.protocolKind, .hlsLocalBridge)

        let mdnsHLS = try NetworkStreamValidator.validate("http://scrypted.local/live.m3u8")
        XCTAssertEqual(mdnsHLS.protocolKind, .hlsLocalBridge)

        let secureHLS = try NetworkStreamValidator.validate("https://bridge.example.com/live.m3u8")
        XCTAssertEqual(secureHLS.protocolKind, .hlsLocalBridge)
    }

    func testValidatorRejectsShellInjectionNonLocalHTTPAndForbiddenSchemes() {
        XCTAssertThrowsError(try NetworkStreamValidator.validate(""))
        XCTAssertThrowsError(try NetworkStreamValidator.validate("rtsp://192.168.1.10/live;rm -rf /"))
        XCTAssertThrowsError(try NetworkStreamValidator.validate("http://example.com/public.m3u8")) { error in
            XCTAssertEqual(error as? NetworkStreamValidationError, .nonLocalHTTPRejected)
        }
        XCTAssertThrowsError(try NetworkStreamValidator.validate("file:///etc/passwd")) { error in
            XCTAssertEqual(error as? NetworkStreamValidationError, .unsupportedScheme)
        }
    }

    func testSanitizedDisplayStringRedactsEmbeddedCredentials() {
        let raw = "rtsp://admin:supersecret@192.168.1.40:554/live"
        let display = NetworkStreamValidator.sanitizedDisplayString(for: raw)
        XCTAssertFalse(display.contains("admin"))
        XCTAssertFalse(display.contains("supersecret"))
        XCTAssertEqual(display, "rtsp://192.168.1.40:554/live")
    }

    @MainActor
    func testNetworkCameraStorePersistsAddAndDelete() throws {
        let suiteName = "com.crispvanelabs.stelrim.netcam.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = NetworkCameraStore(userDefaults: defaults, secretStore: InMemorySecretStore())
        let added = try store.addCamera(name: "Front Door Ring", urlString: "http://192.168.1.25:8080/live.m3u8")
        XCTAssertEqual(store.cameras.count, 1)

        let reloaded = NetworkCameraStore(userDefaults: defaults, secretStore: InMemorySecretStore())
        XCTAssertEqual(reloaded.cameras.first?.name, "Front Door Ring")

        reloaded.deleteCamera(id: added.id)
        XCTAssertTrue(reloaded.cameras.isEmpty)
    }

    @MainActor
    func testNetworkCameraStoreSplitsEmbeddedCredentialsIntoKeychainAndPurgesOnDelete() throws {
        let suiteName = "com.crispvanelabs.stelrim.netcam.keychain.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let secretStore = InMemorySecretStore()
        let store = NetworkCameraStore(userDefaults: defaults, secretStore: secretStore)
        let added = try store.addCamera(name: "Secure RTSP", urlString: "rtsp://admin:supersecret@192.168.1.40:554/live")

        // Verify UserDefaults contains zero embedded credentials
        let rawData = defaults.data(forKey: NetworkCameraStore.storageKey)
        let rawJSON = rawData.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        XCTAssertFalse(rawJSON.contains("supersecret"))
        XCTAssertEqual(added.streamURLString, "rtsp://192.168.1.40:554/live")

        // Verify credential stored in Keychain and purged on delete
        XCTAssertEqual(store.loadStreamCredential(for: added.id), "admin:supersecret")
        store.deleteCamera(id: added.id)
        XCTAssertNil(try secretStore.loadSecret(forAccount: NetworkCameraStore.keychainAccount(for: added.id)))
    }
}

import XCTest
@testable import Stelrim

@MainActor
final class AIKeyManagerTests: XCTestCase {
    private func makeIsolatedManager() -> (AIKeyChainManager, InMemorySecretStore, UserDefaults, String) {
        let suiteName = "com.crispvanelabs.stelrim.aikeys.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        let secretStore = InMemorySecretStore()
        let manager = AIKeyChainManager(secretStore: secretStore, userDefaults: defaults)
        return (manager, secretStore, defaults, suiteName)
    }

    func testAddSaveReorderAndDeletePersistsOrderAndPurgesKeychain() throws {
        let (manager, secretStore, defaults, suiteName) = makeIsolatedManager()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let first = manager.addEmptyKeyRow(provider: .gemini, tier: .free)
        let second = manager.addEmptyKeyRow(provider: .groq, tier: .free)
        let third = manager.addEmptyKeyRow(provider: .openAI, tier: .paid)

        manager.saveAPIKey("dummy-gemini-token-001", for: first.id)
        manager.saveAPIKey("dummy-groq-token-002", for: second.id)
        manager.saveAPIKey("dummy-openai-token-003", for: third.id)

        // Verify zero secrets leak into UserDefaults JSON metadata
        let rawMetadata = defaults.data(forKey: AIKeyChainManager.entriesStorageKey)
        let metadataString = rawMetadata.flatMap { String(data: $0, encoding: .utf8) } ?? ""
        XCTAssertFalse(metadataString.contains("dummy-gemini-token-001"))
        XCTAssertFalse(metadataString.contains("dummy-groq-token-002"))
        XCTAssertFalse(metadataString.contains("dummy-openai-token-003"))

        // Reorder: move #3 (OpenAI) up to #2, then move #2 up to #1
        manager.moveEntryUp(id: third.id)
        manager.moveEntryUp(id: third.id)
        XCTAssertEqual(manager.entries.map(\.id), [third.id, first.id, second.id])

        // Verify order persists across reload
        let reloaded = AIKeyChainManager(secretStore: secretStore, userDefaults: defaults)
        XCTAssertEqual(reloaded.entries.map(\.id), [third.id, first.id, second.id])
        XCTAssertEqual(reloaded.loadAPIKey(for: third.id), "dummy-openai-token-003")

        // Delete paid key everywhere (UI list + Keychain)
        reloaded.deleteEntry(id: third.id)
        XCTAssertEqual(reloaded.entries.map(\.id), [first.id, second.id])
        XCTAssertNil(try secretStore.loadSecret(forAccount: third.keychainAccountID))
    }

    func testGuideline512iConsentGateBlocksTransmissionUntilExplicitOptInAndSupportsRevocation() {
        let (manager, _, defaults, suiteName) = makeIsolatedManager()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let entry = manager.addEmptyKeyRow(provider: .gemini, tier: .free)
        manager.saveAPIKey("dummy-gemini-token-abc", for: entry.id)

        // Blocked before explicit opt-in consent
        XCTAssertFalse(manager.hasConsent(for: .gemini))
        XCTAssertTrue(manager.orderedEligibleEntries().isEmpty)

        // Grant explicit consent -> eligible
        manager.grantConsent(for: .gemini)
        XCTAssertTrue(manager.hasConsent(for: .gemini))
        XCTAssertEqual(manager.orderedEligibleEntries().map(\.id), [entry.id])

        // Revoke consent -> blocked immediately
        manager.revokeConsent(for: .gemini)
        XCTAssertFalse(manager.hasConsent(for: .gemini))
        XCTAssertTrue(manager.orderedEligibleEntries().isEmpty)
    }

    func testFreeKeysAlwaysPrioritizedBeforePaidKeysTopDown() {
        let (manager, _, defaults, suiteName) = makeIsolatedManager()
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let paid1 = manager.addEmptyKeyRow(provider: .openAI, tier: .paid)
        let free1 = manager.addEmptyKeyRow(provider: .gemini, tier: .free)
        let paid2 = manager.addEmptyKeyRow(provider: .groq, tier: .paid)
        let free2 = manager.addEmptyKeyRow(provider: .groq, tier: .free)

        manager.saveAPIKey("paid-1", for: paid1.id)
        manager.saveAPIKey("free-1", for: free1.id)
        manager.saveAPIKey("paid-2", for: paid2.id)
        manager.saveAPIKey("free-2", for: free2.id)

        manager.grantConsent(for: .openAI)
        manager.grantConsent(for: .gemini)
        manager.grantConsent(for: .groq)

        // Even though paid1 is above free1 in the UI list, Free keys ALWAYS run first (top-down), then Paid keys (top-down).
        XCTAssertEqual(
            manager.orderedEligibleEntries().map(\.id),
            [free1.id, free2.id, paid1.id, paid2.id]
        )

        // Delete all free keys -> Paid keys run top-down.
        manager.deleteEntry(id: free1.id)
        manager.deleteEntry(id: free2.id)
        XCTAssertEqual(
            manager.orderedEligibleEntries().map(\.id),
            [paid1.id, paid2.id]
        )
    }
}

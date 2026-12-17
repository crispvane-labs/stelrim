import Foundation
import SwiftUI

@MainActor
public final class AIKeyChainManager: ObservableObject {
    public static let entriesStorageKey = "stelrim.ai.key.entries.v1"
    public static let consentsStorageKey = "stelrim.ai.provider.consents.v1"

    @Published public private(set) var entries: [AIAPIKeyEntry] = []
    @Published public private(set) var consentedProviders: Set<AIProviderKind> = []
    @Published public private(set) var lastErrorMessage: String?

    private let secretStore: any SecretStoreProtocol
    private let userDefaults: UserDefaults

    public init(
        secretStore: any SecretStoreProtocol = KeychainSecretStore(),
        userDefaults: UserDefaults = .standard
    ) {
        self.secretStore = secretStore
        self.userDefaults = userDefaults
        loadPersistedMetadata()
    }

    // MARK: - Add, Update, Reorder, Delete

    @discardableResult
    public func addEmptyKeyRow(
        provider: AIProviderKind = .gemini,
        tier: AIKeyTier = .free,
        label: String = ""
    ) -> AIAPIKeyEntry {
        let entry = AIAPIKeyEntry(
            provider: provider,
            tier: tier,
            label: label,
            customEndpoint: provider.defaultEndpointURL,
            hasSavedKey: false
        )
        entries.append(entry)
        persistEntries()
        return entry
    }

    public func updateMetadata(
        for entryID: UUID,
        provider: AIProviderKind? = nil,
        tier: AIKeyTier? = nil,
        label: String? = nil,
        customEndpoint: String? = nil
    ) {
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        if let provider {
            entries[index].provider = provider
            if provider != .customOpenAICompatible {
                entries[index].customEndpoint = provider.defaultEndpointURL
            }
        }
        if let tier {
            entries[index].tier = tier
        }
        if let label {
            entries[index].label = label
        }
        if let customEndpoint {
            entries[index].customEndpoint = customEndpoint
        }
        persistEntries()
    }

    public func saveAPIKey(_ rawKey: String, for entryID: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == entryID }) else { return }
        let trimmed = rawKey.trimmingCharacters(in: .whitespacesAndNewlines)

        do {
            if trimmed.isEmpty {
                try secretStore.deleteSecret(forAccount: entries[index].keychainAccountID)
                entries[index].hasSavedKey = false
            } else {
                try secretStore.saveSecret(trimmed, forAccount: entries[index].keychainAccountID)
                entries[index].hasSavedKey = true
            }
            lastErrorMessage = nil
            persistEntries()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func loadAPIKey(for entryID: UUID) -> String? {
        guard let entry = entries.first(where: { $0.id == entryID }) else { return nil }
        do {
            return try secretStore.loadSecret(forAccount: entry.keychainAccountID)
        } catch {
            lastErrorMessage = error.localizedDescription
            return nil
        }
    }

    public func moveEntries(fromOffsets source: IndexSet, toOffset destination: Int) {
        entries.move(fromOffsets: source, toOffset: destination)
        persistEntries()
    }

    public func moveEntryUp(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }), index > 0 else { return }
        entries.swapAt(index, index - 1)
        persistEntries()
    }

    public func moveEntryDown(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }), index < entries.count - 1 else { return }
        entries.swapAt(index, index + 1)
        persistEntries()
    }

    /// Permanently deletes the selected API key from macOS Keychain and removes its row everywhere.
    public func deleteEntry(id: UUID) {
        guard let index = entries.firstIndex(where: { $0.id == id }) else { return }
        let accountID = entries[index].keychainAccountID
        do {
            try secretStore.deleteSecret(forAccount: accountID)
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = error.localizedDescription
        }
        entries.remove(at: index)
        persistEntries()
    }

    // MARK: - Apple Guideline 5.1.2(i) Explicit AI Consent Gate

    public func hasConsent(for provider: AIProviderKind) -> Bool {
        consentedProviders.contains(provider)
    }

    public func grantConsent(for provider: AIProviderKind) {
        consentedProviders.insert(provider)
        persistConsents()
    }

    public func revokeConsent(for provider: AIProviderKind) {
        consentedProviders.remove(provider)
        persistConsents()
    }

    public func revokeAllConsents() {
        consentedProviders.removeAll()
        persistConsents()
    }

    /// Hard gate: returns true ONLY when a key is saved in Keychain AND the user explicitly consented to that provider.
    public func canTransmitAudio(for entry: AIAPIKeyEntry) -> Bool {
        entry.hasSavedKey && hasConsent(for: entry.provider)
    }

    /// Returns top-to-bottom priority list of eligible keys ready for waterfall fallback.
    /// Always tries all eligible Free keys first (top-to-bottom), then falls back to Paid keys (top-to-bottom)
    /// when no Free keys exist or all Free keys fail.
    public func orderedEligibleEntries() -> [AIAPIKeyEntry] {
        let eligible = entries.filter { canTransmitAudio(for: $0) }
        let freeKeys = eligible.filter { $0.tier == .free }
        let paidKeys = eligible.filter { $0.tier == .paid }
        return freeKeys + paidKeys
    }

    // MARK: - Private Persistence (Zero Secrets)

    private func loadPersistedMetadata() {
        if let data = userDefaults.data(forKey: Self.entriesStorageKey),
           let decoded = try? JSONDecoder().decode([AIAPIKeyEntry].self, from: data) {
            entries = decoded
        }

        if let consentRaw = userDefaults.array(forKey: Self.consentsStorageKey) as? [String] {
            consentedProviders = Set(consentRaw.compactMap(AIProviderKind.init(rawValue:)))
        }
    }

    private func persistEntries() {
        if let data = try? JSONEncoder().encode(entries) {
            userDefaults.set(data, forKey: Self.entriesStorageKey)
        }
    }

    private func persistConsents() {
        let rawValues = consentedProviders.map(\.rawValue).sorted()
        userDefaults.set(rawValues, forKey: Self.consentsStorageKey)
    }
}

import SwiftUI

struct AIKeysManagementView: View {
    @ObservedObject var keyManager: AIKeyChainManager
    @Environment(\.dismiss) private var dismiss
    @State private var pendingConsentProvider: AIProviderKind?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("AI Caption API Keys (BYOK)")
                        .font(.title2.bold())
                    Text("Free API keys are always used first (top to bottom), falling back to Paid API keys (top to bottom) if no Free keys exist or all Free keys fail. Secrets are stored strictly in macOS Keychain.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            HStack(spacing: 12) {
                Button {
                    keyManager.addEmptyKeyRow(provider: .gemini, tier: .free)
                } label: {
                    Label("Add API Key", systemImage: "plus")
                        .frame(minHeight: 24)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel("Add additional AI API key row")

                if !keyManager.consentedProviders.isEmpty {
                    Button(role: .destructive) {
                        keyManager.revokeAllConsents()
                    } label: {
                        Label("Revoke All AI Consent", systemImage: "hand.raised.slash")
                            .frame(minHeight: 24)
                    }
                    .buttonStyle(.bordered)
                }

                Spacer()

                Text("\(keyManager.orderedEligibleEntries().count) ready")
                    .font(.caption.bold())
                    .foregroundStyle(.secondary)
            }

            if let error = keyManager.lastErrorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            if keyManager.entries.isEmpty {
                VStack(spacing: 10) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("No AI API Keys Configured")
                        .font(.headline)
                    Text("Click + Add API Key to add free or paid AI keys (Google Gemini, Groq Whisper, OpenAI, or Custom). Captions stay disabled until you add a key and grant explicit consent.")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 420)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            } else {
                List {
                    ForEach(Array(keyManager.entries.enumerated()), id: \.element.id) { index, entry in
                        AIKeyRowView(
                            priorityNumber: index + 1,
                            isFirst: index == 0,
                            isLast: index == keyManager.entries.count - 1,
                            entry: entry,
                            keyManager: keyManager,
                            onRequestConsent: { provider in
                                pendingConsentProvider = provider
                            }
                        )
                    }
                    .onMove { source, destination in
                        keyManager.moveEntries(fromOffsets: source, toOffset: destination)
                    }
                }
                .listStyle(.inset)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(24)
        .frame(minWidth: 680, minHeight: 480)
        .sheet(item: $pendingConsentProvider) { provider in
            AIProviderConsentSheet(
                provider: provider,
                onAccept: {
                    keyManager.grantConsent(for: provider)
                    pendingConsentProvider = nil
                },
                onDecline: {
                    pendingConsentProvider = nil
                }
            )
        }
    }
}

private struct AIKeyRowView: View {
    let priorityNumber: Int
    let isFirst: Bool
    let isLast: Bool
    let entry: AIAPIKeyEntry
    @ObservedObject var keyManager: AIKeyChainManager
    let onRequestConsent: (AIProviderKind) -> Void

    @State private var keyInputText: String = ""
    @State private var revealSecret: Bool = false

    private var hasConsent: Bool {
        keyManager.hasConsent(for: entry.provider)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                // Three-horizontal-lines reorder handle (≡)
                Image(systemName: "line.3.horizontal")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .help("Drag to reorder fallback priority (top key runs first)")
                    .accessibilityLabel("Reorder handle for key priority \(priorityNumber)")

                Text("#\(priorityNumber)")
                    .font(.system(.caption, design: .monospaced).bold())
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Color.accentColor.opacity(0.18), in: Capsule())

                Picker("Provider", selection: Binding(
                    get: { entry.provider },
                    set: { keyManager.updateMetadata(for: entry.id, provider: $0) }
                )) {
                    ForEach(AIProviderKind.allCases) { provider in
                        Text(provider.displayName).tag(provider)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 210)

                Picker("Tier", selection: Binding(
                    get: { entry.tier },
                    set: { keyManager.updateMetadata(for: entry.id, tier: $0) }
                )) {
                    ForEach(AIKeyTier.allCases) { tier in
                        Text(tier.displayName).tag(tier)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 110)

                Spacer()

                // Accessible WCAG 2.2 AA Move Up / Move Down buttons
                Button {
                    keyManager.moveEntryUp(id: entry.id)
                } label: {
                    Image(systemName: "chevron.up")
                        .frame(minWidth: 24, minHeight: 24)
                }
                .buttonStyle(.borderless)
                .disabled(isFirst)
                .accessibilityLabel("Move key priority \(priorityNumber) up")

                Button {
                    keyManager.moveEntryDown(id: entry.id)
                } label: {
                    Image(systemName: "chevron.down")
                        .frame(minWidth: 24, minHeight: 24)
                }
                .buttonStyle(.borderless)
                .disabled(isLast)
                .accessibilityLabel("Move key priority \(priorityNumber) down")

                // Delete selected API key and row everywhere
                Button(role: .destructive) {
                    keyInputText = ""
                    keyManager.deleteEntry(id: entry.id)
                } label: {
                    Image(systemName: "trash")
                        .frame(minWidth: 24, minHeight: 24)
                }
                .buttonStyle(.borderless)
                .help("Permanently delete this API key from Keychain and remove this row")
                .accessibilityLabel("Delete API key priority \(priorityNumber)")
            }

            HStack(spacing: 8) {
                Group {
                    if revealSecret {
                        TextField("Paste API key (stored in macOS Keychain)", text: $keyInputText)
                    } else {
                        SecureField("Paste API key (stored in macOS Keychain)", text: $keyInputText)
                    }
                }
                .textFieldStyle(.roundedBorder)
                .onChange(of: keyInputText) { _, newValue in
                    keyManager.saveAPIKey(newValue, for: entry.id)
                }

                Button {
                    revealSecret.toggle()
                } label: {
                    Image(systemName: revealSecret ? "eye.slash" : "eye")
                        .frame(minWidth: 24, minHeight: 24)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(revealSecret ? "Hide API key" : "Show API key")

                if hasConsent {
                    Button {
                        keyManager.revokeConsent(for: entry.provider)
                    } label: {
                        Label("Consented", systemImage: "checkmark.shield.fill")
                            .font(.caption)
                    }
                    .buttonStyle(.bordered)
                    .tint(.green)
                    .help("Click to revoke audio-sharing consent for \(entry.provider.displayName)")
                } else {
                    Button {
                        onRequestConsent(entry.provider)
                    } label: {
                        Label("Grant Consent", systemImage: "exclamationmark.shield")
                            .font(.caption)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.orange)
                    .help("Required by Apple Guideline 5.1.2(i) before sending audio to \(entry.provider.displayName)")
                }
            }

            if entry.provider == .customOpenAICompatible {
                TextField(
                    "Custom OpenAI-compatible transcription URL (https://...)",
                    text: Binding(
                        get: { entry.customEndpoint },
                        set: { keyManager.updateMetadata(for: entry.id, customEndpoint: $0) }
                    )
                )
                .textFieldStyle(.roundedBorder)
                .font(.caption)
            }
        }
        .padding(.vertical, 6)
        .onAppear {
            if let existing = keyManager.loadAPIKey(for: entry.id) {
                keyInputText = existing
            }
        }
    }
}

private struct AIProviderConsentSheet: View {
    let provider: AIProviderKind
    let onAccept: () -> Void
    let onDecline: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 10) {
                Image(systemName: "lock.shield.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text("Third-Party AI Data Consent")
                    .font(.title3.bold())
            }

            Text("Provider: \(provider.displayName)")
                .font(.headline)

            Text(provider.consentDisclosureText)
                .font(.body)
                .fixedSize(horizontal: false, vertical: true)

            Text("Zero-PII Guarantee: Stelrim never sends your video frames or any data without your explicit consent. Only narration audio is sent when you trigger caption generation.")
                .font(.caption)
                .foregroundStyle(.secondary)

            HStack {
                Spacer()
                Button("Decline") {
                    onDecline()
                }
                .keyboardShortcut(.cancelAction)

                Button("Accept & Enable \(provider.displayName)") {
                    onAccept()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(24)
        .frame(width: 480)
    }
}

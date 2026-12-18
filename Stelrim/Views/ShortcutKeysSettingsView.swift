import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutKeysSettingsView: View {
    @ObservedObject var shortcutManager: ShortcutKeyManager
    @Environment(\.dismiss) private var dismiss

    @State private var capturingAction: ShortcutAction?
    @State private var captureMonitor: Any?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Shortcut Keys")
                        .font(.title2.bold())
                    Text("Assign custom keyboard shortcuts to any Stelrim action. By default, no shortcut keys are assigned until you set them.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Done") {
                    stopCapturing()
                    dismiss()
                }
                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
            }

            Divider()

            ScrollView(.vertical) {
                VStack(spacing: 10) {
                    ForEach(ShortcutAction.alphabeticalActions) { action in
                        HStack(spacing: 12) {
                            Text(action.displayName)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            if capturingAction == action {
                                Text("Press keys… (Esc to cancel)")
                                    .font(.caption.bold())
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Color.orange.opacity(0.14), in: RoundedRectangle(cornerRadius: 6))
                            } else {
                                Text(shortcutManager.formattedShortcut(for: action))
                                    .font(.system(.callout, design: .monospaced))
                                    .foregroundStyle(shortcutManager.shortcut(for: action) == nil ? .secondary : .primary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                            }

                            Button(capturingAction == action ? "Cancel" : "Set Shortcut") {
                                if capturingAction == action {
                                    stopCapturing()
                                } else {
                                    beginCapturing(for: action)
                                }
                            }
                            .buttonStyle(StelrimHighContrastButtonStyle(isSelected: capturingAction == action, compact: true))

                            Button("Clear") {
                                if capturingAction == action {
                                    stopCapturing()
                                }
                                shortcutManager.clearShortcut(for: action)
                            }
                            .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                            .disabled(shortcutManager.shortcut(for: action) == nil)
                        }
                        .padding(.vertical, 4)
                        Divider()
                    }
                }
                .padding(.trailing, 10)
            }
            .scrollIndicators(.visible)

            if let note = shortcutManager.lastStatusNote {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack {
                Button("Clear All Shortcuts") {
                    stopCapturing()
                    shortcutManager.clearAllShortcuts()
                }
                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                .disabled(shortcutManager.assignments.isEmpty)

                Spacer()

                Text("Tip: View all assigned shortcuts alphabetically anytime under Help → Shortcut Keys.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(24)
        .frame(minWidth: 620, minHeight: 480)
        .onDisappear {
            stopCapturing()
        }
    }

    private func beginCapturing(for action: ShortcutAction) {
        stopCapturing()
        capturingAction = action
        shortcutManager.isCapturingShortcut = true

        captureMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == UInt16(kVK_Escape) {
                stopCapturing()
                return nil
            }
            if let captured = KeyShortcut.from(event: event) {
                shortcutManager.assign(captured, to: action)
                stopCapturing()
                return nil
            }
            return nil
        }
    }

    private func stopCapturing() {
        if let monitor = captureMonitor {
            NSEvent.removeMonitor(monitor)
            captureMonitor = nil
        }
        capturingAction = nil
        shortcutManager.isCapturingShortcut = false
    }
}

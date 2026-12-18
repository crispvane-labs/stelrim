import SwiftUI

struct HelpDocumentSheet: View {
    let topic: HelpTopic
    @ObservedObject var shortcutManager: ShortcutKeyManager
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(topic.title)
                    .font(.title2.bold())
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                .keyboardShortcut(.cancelAction)
            }

            Divider()

            if topic == .shortcutKeys {
                Text(topic.summaryBody)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                ScrollView(.vertical) {
                    VStack(spacing: 8) {
                        ForEach(ShortcutAction.alphabeticalActions) { action in
                            HStack {
                                Text(action.displayName)
                                    .font(.body)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Text(shortcutManager.formattedShortcut(for: action))
                                    .font(.system(.callout, design: .monospaced))
                                    .foregroundStyle(shortcutManager.shortcut(for: action) == nil ? .secondary : .primary)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 4)
                                    .background(Color.secondary.opacity(0.12), in: RoundedRectangle(cornerRadius: 6))
                            }
                            .padding(.vertical, 2)
                            Divider()
                        }
                    }
                    .padding(.trailing, 8)
                }
                .scrollIndicators(.visible)
            } else {
                ScrollView {
                    Text(topic.summaryBody)
                        .font(.body)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(24)
        .frame(minWidth: 500, minHeight: 360)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(topic.title)
    }
}

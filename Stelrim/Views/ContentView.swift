import SwiftUI

struct ContentView: View {
    @ObservedObject var themeManager: AppThemeManager
    @Binding var selectedHelpTopic: HelpTopic?

    var body: some View {
        HStack(spacing: 24) {
            // 9:16 Vertical Shorts Stage Placeholder (Feature 1 will mount live AVFoundation preview here)
            ZStack {
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.black.opacity(0.88))
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(.secondary.opacity(0.35), lineWidth: 1)
                    )

                VStack(spacing: 12) {
                    Image(systemName: "video.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(.white)
                    Text("9:16 Vertical Stage")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("1080 × 1920 Default • Up to 4K 60 fps")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                }
                .padding()
            }
            .aspectRatio(9.0 / 16.0, contentMode: .fit)
            .frame(minHeight: 420)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("9 by 16 vertical video preview stage, 1080 by 1920 default, up to 4K 60 frames per second")

            VStack(alignment: .leading, spacing: 16) {
                Text("Stelrim")
                    .font(.largeTitle.bold())

                Text("Local-first macOS 9:16 YouTube Shorts recorder with ordered BYOK AI captions.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Divider()

                Label("Appearance: \(themeManager.preference.displayName)", systemImage: themeManager.preference == .dark ? "moon.fill" : "sun.max.fill")
                    .font(.callout)

                Button {
                    themeManager.toggleLightDarkMode()
                } label: {
                    Label("Switch Light/Dark modes", systemImage: "circle.lefthalf.filled")
                        .frame(minHeight: 24)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityHint("Toggles Stelrim between Light Mode and Dark Mode")

                Button {
                    selectedHelpTopic = .privacyAndSecurity
                } label: {
                    Label("Privacy & Security", systemImage: "lock.shield")
                        .frame(minHeight: 24)
                }
                .buttonStyle(.bordered)

                Spacer()

                Text("Shell Scaffold Ready • Phase 2 Feature 1 Next")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(minWidth: 280, maxWidth: 360, alignment: .leading)
        }
        .padding(24)
        .frame(minWidth: 680, minHeight: 520)
    }
}

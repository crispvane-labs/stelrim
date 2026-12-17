import AppKit
import SwiftUI

@main
struct StelrimApp: App {
    @NSApplicationDelegateAdaptor(StelrimAppDelegate.self) private var appDelegate
    @StateObject private var themeManager = AppThemeManager()
    @StateObject private var aiKeyManager = AIKeyChainManager()
    @StateObject private var captureController = VerticalCaptureController()
    @StateObject private var shortcutManager = ShortcutKeyManager()
    @State private var selectedHelpTopic: HelpTopic?
    @State private var isShowingAIKeysSheet = false
    @State private var isShowingPreferredSourcesSheet = false
    @State private var isShowingShortcutKeysSheet = false
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(
                themeManager: themeManager,
                aiKeyManager: aiKeyManager,
                captureController: captureController,
                shortcutManager: shortcutManager,
                selectedHelpTopic: $selectedHelpTopic,
                isShowingAIKeysSheet: $isShowingAIKeysSheet
            )
            .preferredColorScheme(themeManager.preference.colorScheme)
            .onAppear {
                themeManager.applyToApplication()
                appDelegate.reopenHandler = {
                    openWindow(id: "main")
                }
                if let mainMenu = NSApp.mainMenu {
                    MenuBarCoordinator.sortTopLevelMenusAlphabetically(in: mainMenu)
                }
                registerAppLevelShortcuts()
            }
            .sheet(item: $selectedHelpTopic) { topic in
                HelpDocumentSheet(topic: topic, shortcutManager: shortcutManager)
                    .preferredColorScheme(themeManager.preference.colorScheme)
            }
            .sheet(isPresented: $isShowingAIKeysSheet) {
                AIKeysManagementView(keyManager: aiKeyManager)
                    .preferredColorScheme(themeManager.preference.colorScheme)
            }
            .sheet(isPresented: $isShowingPreferredSourcesSheet) {
                PreferredSourcesSettingsView(captureController: captureController)
                    .preferredColorScheme(themeManager.preference.colorScheme)
            }
            .sheet(isPresented: $isShowingShortcutKeysSheet) {
                ShortcutKeysSettingsView(shortcutManager: shortcutManager)
                    .preferredColorScheme(themeManager.preference.colorScheme)
            }
        }
        .commands {
            CommandMenu("Settings") {
                Button("Manage AI API Keys & Consent…") {
                    isShowingAIKeysSheet = true
                }

                Button("Preferred Camera & Microphone…") {
                    isShowingPreferredSourcesSheet = true
                }

                Button("Shortcut Keys…") {
                    isShowingShortcutKeysSheet = true
                }

                Button("Switch App Light/Dark modes") {
                    themeManager.toggleLightDarkMode()
                }
            }

            CommandGroup(replacing: .help) {
                ForEach(MenuBarCoordinator.expectedHelpTopicTitles, id: \.self) { title in
                    if let topic = HelpTopic(rawValue: title) {
                        Button(topic.title) {
                            selectedHelpTopic = topic
                        }
                    }
                }
            }

            CommandGroup(after: .windowArrangement) {
                Button("Show Main Window") {
                    openWindow(id: "main")
                }
            }
        }
    }

    private func registerAppLevelShortcuts() {
        shortcutManager.registerHandler(for: .manageAIKeys) {
            isShowingAIKeysSheet = true
        }
        shortcutManager.registerHandler(for: .managePreferredSources) {
            isShowingPreferredSourcesSheet = true
        }
        shortcutManager.registerHandler(for: .manageShortcutKeys) {
            isShowingShortcutKeysSheet = true
        }
        shortcutManager.registerHandler(for: .switchAppTheme) {
            themeManager.toggleLightDarkMode()
        }
        shortcutManager.registerHandler(for: .showMainWindow) {
            openWindow(id: "main")
        }
    }
}

import AppKit
import SwiftUI

@main
struct StelrimApp: App {
    @NSApplicationDelegateAdaptor(StelrimAppDelegate.self) private var appDelegate
    @StateObject private var themeManager = AppThemeManager()
    @StateObject private var aiKeyManager = AIKeyChainManager()
    @StateObject private var captureController = VerticalCaptureController()
    @State private var selectedHelpTopic: HelpTopic?
    @State private var isShowingAIKeysSheet = false
    @State private var isShowingPreferredSourcesSheet = false
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(
                themeManager: themeManager,
                aiKeyManager: aiKeyManager,
                captureController: captureController,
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
            }
            .sheet(item: $selectedHelpTopic) { topic in
                HelpDocumentSheet(topic: topic)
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
        }
        .commands {
            CommandMenu("Settings") {
                Button("Manage AI API Keys & Consent…") {
                    isShowingAIKeysSheet = true
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Button("Preferred Camera & Microphone…") {
                    isShowingPreferredSourcesSheet = true
                }
                .keyboardShortcut("p", modifiers: [.command, .shift])

                Button("Switch App Light/Dark modes") {
                    themeManager.toggleLightDarkMode()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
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
                .keyboardShortcut("0", modifiers: [.command])
            }
        }
    }
}

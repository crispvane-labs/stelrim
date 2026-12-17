import AppKit
import SwiftUI

@main
struct StelrimApp: App {
    @NSApplicationDelegateAdaptor(StelrimAppDelegate.self) private var appDelegate
    @StateObject private var themeManager = AppThemeManager()
    @StateObject private var aiKeyManager = AIKeyChainManager()
    @StateObject private var libraryStore = ShortsLibraryStore()
    @State private var selectedHelpTopic: HelpTopic?
    @State private var isShowingAIKeysSheet = false
    @State private var isShowingLibrarySearchSheet = false
    @State private var librarySearchQuery = ""
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(
                themeManager: themeManager,
                aiKeyManager: aiKeyManager,
                libraryStore: libraryStore,
                selectedHelpTopic: $selectedHelpTopic,
                isShowingAIKeysSheet: $isShowingAIKeysSheet,
                isShowingLibrarySearchSheet: $isShowingLibrarySearchSheet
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
            .sheet(isPresented: $isShowingLibrarySearchSheet) {
                LibrarySearchView(libraryStore: libraryStore, searchQuery: $librarySearchQuery)
                    .preferredColorScheme(themeManager.preference.colorScheme)
            }
        }
        .commands {
            CommandGroup(after: .textEditing) {
                Button("Search Local Shorts & Captions…") {
                    isShowingLibrarySearchSheet = true
                }
                .keyboardShortcut("f", modifiers: [.command])
            }

            CommandMenu("Settings") {
                Button("Manage AI API Keys & Consent…") {
                    isShowingAIKeysSheet = true
                }
                .keyboardShortcut("k", modifiers: [.command, .shift])

                Button("Switch Light/Dark modes") {
                    themeManager.toggleLightDarkMode()
                }
                .keyboardShortcut("d", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .help) {
                ForEach(MenuBarCoordinator.expectedHelpTopicTitles, id: \.self) { title in
                    if let topic = HelpTopic(rawValue: title) {
                        Button(topic.title) {
                            if topic == .insertSearchOperator {
                                isShowingLibrarySearchSheet = true
                            } else {
                                selectedHelpTopic = topic
                            }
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

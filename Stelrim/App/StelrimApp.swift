import AppKit
import SwiftUI

@main
struct StelrimApp: App {
    @NSApplicationDelegateAdaptor(StelrimAppDelegate.self) private var appDelegate
    @StateObject private var themeManager = AppThemeManager()
    @StateObject private var captureController = VerticalCaptureController()
    @StateObject private var shortcutManager = ShortcutKeyManager()
    @State private var selectedHelpTopic: HelpTopic?
    @State private var isShowingPreferredSourcesSheet = false
    @State private var isShowingShortcutKeysSheet = false
    @AppStorage("stelrim.view.zoomScale.v1") private var uiZoomScale: Double = 1.0
    @Environment(\.openWindow) private var openWindow

    var body: some Scene {
        WindowGroup(id: "main") {
            ContentView(
                themeManager: themeManager,
                captureController: captureController,
                shortcutManager: shortcutManager,
                uiZoomScale: CGFloat(uiZoomScale),
                selectedHelpTopic: $selectedHelpTopic
            )
            .preferredColorScheme(themeManager.preference.colorScheme)
            .onAppear {
                themeManager.applyToApplication()
                appDelegate.reopenHandler = {
                    showMainWindow()
                }
                appDelegate.willTerminateHandler = {
                    captureController.teardownOnTermination()
                }
                appDelegate.isRecordingProvider = {
                    captureController.isRecording
                }
                appDelegate.finishRecordingBeforeTermination = {
                    await captureController.stopRecordingAndSave()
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
            CommandGroup(replacing: .newItem) {}
            CommandGroup(replacing: .saveItem) {
                Button("Close Window") {
                    NSApp.keyWindow?.performClose(nil)
                }
            }

            CommandGroup(replacing: .sidebar) {}
            CommandGroup(replacing: .toolbar) {
                Button("Reload") {
                    reloadAppView()
                }

                Button("Force Reload") {
                    forceReloadAppView()
                }

                Divider()

                Button("Actual Size") {
                    uiZoomScale = 1.0
                }

                Button("Zoom In") {
                    uiZoomScale = min(1.5, ((uiZoomScale + 0.1) * 10).rounded() / 10)
                }

                Button("Zoom Out") {
                    uiZoomScale = max(0.7, ((uiZoomScale - 0.1) * 10).rounded() / 10)
                }

                Divider()

                Button("Toggle Full Screen") {
                    NSApp.keyWindow?.toggleFullScreen(nil)
                }
            }

            CommandMenu("Settings") {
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
                    showMainWindow()
                }
            }
        }
    }

    /// Brings the existing main window forward instead of opening a second one that would share the
    /// same capture session (`openWindow(id:)` on a `WindowGroup` always creates a new window).
    private func showMainWindow() {
        if let existing = NSApp.windows.first(where: { $0.canBecomeMain && ($0.isVisible || $0.isMiniaturized) }) {
            if existing.isMiniaturized {
                existing.deminiaturize(nil)
            }
            existing.makeKeyAndOrderFront(nil)
        } else {
            openWindow(id: "main")
        }
    }

    private func reloadAppView() {
        captureController.discoveryService.refreshCameras()
        captureController.microphoneDiscoveryService.refreshMicrophones()
        captureController.refreshMicMode()
        captureController.applyPreferredCameraIfAvailable(forceConfigure: false)
        captureController.applyPreferredMicrophoneIfAvailable(forceConfigure: false)
    }

    private func forceReloadAppView() {
        Task {
            await captureController.forceReloadCaptureSession()
        }
    }

    private func registerAppLevelShortcuts() {
        shortcutManager.registerHandler(for: .actualSize) {
            uiZoomScale = 1.0
        }
        shortcutManager.registerHandler(for: .closeWindow) {
            NSApp.keyWindow?.performClose(nil)
        }
        shortcutManager.registerHandler(for: .forceReload) {
            forceReloadAppView()
        }
        shortcutManager.registerHandler(for: .managePreferredSources) {
            isShowingPreferredSourcesSheet = true
        }
        shortcutManager.registerHandler(for: .manageShortcutKeys) {
            isShowingShortcutKeysSheet = true
        }
        shortcutManager.registerHandler(for: .reload) {
            reloadAppView()
        }
        shortcutManager.registerHandler(for: .showMainWindow) {
            showMainWindow()
        }
        shortcutManager.registerHandler(for: .switchAppTheme) {
            themeManager.toggleLightDarkMode()
        }
        shortcutManager.registerHandler(for: .toggleFullScreen) {
            NSApp.keyWindow?.toggleFullScreen(nil)
        }
        shortcutManager.registerHandler(for: .zoomIn) {
            uiZoomScale = min(1.5, ((uiZoomScale + 0.1) * 10).rounded() / 10)
        }
        shortcutManager.registerHandler(for: .zoomOut) {
            uiZoomScale = max(0.7, ((uiZoomScale - 0.1) * 10).rounded() / 10)
        }
    }
}

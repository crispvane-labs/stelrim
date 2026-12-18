import AppKit

@MainActor
public final class StelrimAppDelegate: NSObject, NSApplicationDelegate {
    public var reopenHandler: (() -> Void)?
    public var willTerminateHandler: (() -> Void)?
    /// Reports whether a recording is in progress when the user quits.
    public var isRecordingProvider: (@MainActor () -> Bool)?
    /// Finalizes and saves the in-progress recording before the app is allowed to terminate.
    public var finishRecordingBeforeTermination: (@MainActor () async -> Void)?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        DispatchQueue.main.async {
            if let mainMenu = NSApp.mainMenu {
                MenuBarCoordinator.sortTopLevelMenusAlphabetically(in: mainMenu)
            }
        }
    }

    /// Quitting mid-recording must not discard the take: finish the MP4 and save it first.
    public func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let finishRecording = finishRecordingBeforeTermination, isRecordingProvider?() == true else {
            return .terminateNow
        }
        Task { @MainActor in
            await finishRecording()
            sender.reply(toApplicationShouldTerminate: true)
        }
        return .terminateLater
    }

    public func applicationWillTerminate(_ notification: Notification) {
        willTerminateHandler?()
    }

    public func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            reopenHandler?()
            for window in sender.windows where window.canBecomeMain {
                window.makeKeyAndOrderFront(nil)
                return true
            }
        }
        return true
    }
}

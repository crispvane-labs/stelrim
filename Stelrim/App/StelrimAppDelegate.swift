import AppKit

@MainActor
public final class StelrimAppDelegate: NSObject, NSApplicationDelegate {
    public var reopenHandler: (() -> Void)?
    public var willTerminateHandler: (() -> Void)?

    public func applicationDidFinishLaunching(_ notification: Notification) {
        NSWindow.allowsAutomaticWindowTabbing = false
        DispatchQueue.main.async {
            if let mainMenu = NSApp.mainMenu {
                MenuBarCoordinator.sortTopLevelMenusAlphabetically(in: mainMenu)
            }
        }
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

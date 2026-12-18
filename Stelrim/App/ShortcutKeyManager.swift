import AppKit
import Carbon.HIToolbox
import Foundation

/// All user-triggerable actions in Stelrim that can be bound to custom keyboard shortcuts.
public enum ShortcutAction: String, CaseIterable, Identifiable, Codable, Sendable {
    case actualSize
    case chooseSaveFolder
    case closeWindow
    case forceReload
    case managePreferredSources
    case pauseResumeRecording
    case refreshDevices
    case reload
    case manageShortcutKeys
    case showMainWindow
    case startRecording
    case stopRecording
    case switchAppTheme
    case toggleFullScreen
    case toggleMuteMicrophone
    case toggleSafeZoneGuide
    case zoomIn
    case zoomOut

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .actualSize:
            return "Actual Size"
        case .chooseSaveFolder:
            return "Choose Save Recordings Folder"
        case .closeWindow:
            return "Close Window"
        case .forceReload:
            return "Force Reload"
        case .managePreferredSources:
            return "Preferred Camera & Microphone"
        case .pauseResumeRecording:
            return "Pause / Resume Recording"
        case .refreshDevices:
            return "Refresh Cameras & Microphones"
        case .reload:
            return "Reload"
        case .manageShortcutKeys:
            return "Shortcut Keys Settings"
        case .showMainWindow:
            return "Show Main Window"
        case .startRecording:
            return "Start 9:16 Recording"
        case .stopRecording:
            return "Stop Recording"
        case .switchAppTheme:
            return "Switch App Light/Dark Modes"
        case .toggleFullScreen:
            return "Toggle Full Screen"
        case .toggleMuteMicrophone:
            return "Toggle Mute Microphone"
        case .toggleSafeZoneGuide:
            return "Toggle Shorts Safe-Zone Guide"
        case .zoomIn:
            return "Zoom In"
        case .zoomOut:
            return "Zoom Out"
        }
    }

    /// All actions sorted alphabetically by display title.
    public static var alphabeticalActions: [ShortcutAction] {
        allCases.sorted {
            $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending
        }
    }
}

/// Serializable keyboard shortcut representation (key code + modifier flags).
public struct KeyShortcut: Codable, Equatable, Hashable, Sendable {
    public let keyCode: UInt16
    public let keyDisplay: String
    public let command: Bool
    public let option: Bool
    public let control: Bool
    public let shift: Bool

    public init(
        keyCode: UInt16,
        keyDisplay: String,
        command: Bool = false,
        option: Bool = false,
        control: Bool = false,
        shift: Bool = false
    ) {
        self.keyCode = keyCode
        self.keyDisplay = keyDisplay
        self.command = command
        self.option = option
        self.control = control
        self.shift = shift
    }

    public var hasCommandOptionOrControl: Bool {
        command || option || control
    }

    public var formattedDisplay: String {
        var result = ""
        if control { result += "⌃" }
        if option { result += "⌥" }
        if shift { result += "⇧" }
        if command { result += "⌘" }
        result += keyDisplay
        return result
    }

    public static func from(event: NSEvent) -> KeyShortcut? {
        // Ignore Escape (reserved for cancelling shortcut capture) and bare modifier-only events.
        if event.keyCode == UInt16(kVK_Escape) {
            return nil
        }
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard let label = displayName(for: event) else {
            return nil
        }
        return KeyShortcut(
            keyCode: event.keyCode,
            keyDisplay: label,
            command: flags.contains(.command),
            option: flags.contains(.option),
            control: flags.contains(.control),
            shift: flags.contains(.shift)
        )
    }

    public func matches(event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        return event.keyCode == keyCode
            && flags.contains(.command) == command
            && flags.contains(.option) == option
            && flags.contains(.control) == control
            && flags.contains(.shift) == shift
    }

    private static func displayName(for event: NSEvent) -> String? {
        switch Int(event.keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default:
            guard let chars = event.charactersIgnoringModifiers?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !chars.isEmpty else {
                return nil
            }
            return chars.uppercased()
        }
    }
}

/// Manages customizable keyboard shortcuts for every app action.
/// Vanilla / first-startup default: NO shortcut keys are assigned to any action.
@MainActor
public final class ShortcutKeyManager: ObservableObject {
    public static let storageKey = "stelrim.settings.shortcuts.v1"

    @Published public private(set) var assignments: [ShortcutAction: KeyShortcut] = [:]
    @Published public var isCapturingShortcut: Bool = false
    @Published public private(set) var lastStatusNote: String?

    private let userDefaults: UserDefaults
    private var handlers: [ShortcutAction: @MainActor () -> Void] = [:]
    nonisolated(unsafe) private var keyMonitor: Any?

    public init(userDefaults: UserDefaults = .standard, installEventMonitor: Bool = true) {
        self.userDefaults = userDefaults
        self.assignments = Self.loadAssignments(from: userDefaults)
        if installEventMonitor {
            startMonitoringEvents()
        }
    }

    deinit {
        if let monitor = keyMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    public func shortcut(for action: ShortcutAction) -> KeyShortcut? {
        assignments[action]
    }

    public func formattedShortcut(for action: ShortcutAction) -> String {
        assignments[action]?.formattedDisplay ?? "Not Assigned"
    }

    @discardableResult
    public func assign(_ shortcut: KeyShortcut, to action: ShortcutAction) -> ShortcutAction? {
        var displacedAction: ShortcutAction?
        for (existingAction, existingShortcut) in assignments where existingShortcut == shortcut && existingAction != action {
            assignments.removeValue(forKey: existingAction)
            displacedAction = existingAction
        }
        assignments[action] = shortcut
        saveAssignments()
        if let displacedAction {
            lastStatusNote = "Assigned \(shortcut.formattedDisplay) to \(action.displayName) (cleared from \(displacedAction.displayName))."
        } else {
            lastStatusNote = "Assigned \(shortcut.formattedDisplay) to \(action.displayName)."
        }
        return displacedAction
    }

    public func clearShortcut(for action: ShortcutAction) {
        assignments.removeValue(forKey: action)
        saveAssignments()
        lastStatusNote = "Cleared shortcut for \(action.displayName)."
    }

    public func clearAllShortcuts() {
        assignments.removeAll()
        saveAssignments()
        lastStatusNote = "Cleared all shortcut keys."
    }

    public func registerHandler(for action: ShortcutAction, handler: @escaping @MainActor () -> Void) {
        handlers[action] = handler
    }

    public func action(matching event: NSEvent) -> ShortcutAction? {
        for (action, shortcut) in assignments {
            if shortcut.matches(event: event) {
                return action
            }
        }
        return nil
    }

    private func startMonitoringEvents() {
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            if self.isCapturingShortcut {
                return event
            }
            // Never swallow keystrokes meant for a modal panel (for example the folder chooser's name field).
            if NSApp.modalWindow != nil {
                return event
            }
            guard let matchedAction = self.action(matching: event),
                  let shortcut = self.assignments[matchedAction] else {
                return event
            }

            // While typing inside a text field, allow unmodified keys to type normally.
            let isTypingInTextView = NSApp.keyWindow?.firstResponder is NSTextView
            if isTypingInTextView && !shortcut.hasCommandOptionOrControl {
                return event
            }

            if let handler = self.handlers[matchedAction] {
                handler()
                return nil
            }
            return event
        }
    }

    private func saveAssignments() {
        let stringKeyed = Dictionary(uniqueKeysWithValues: assignments.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(stringKeyed) {
            userDefaults.set(data, forKey: Self.storageKey)
        }
    }

    private static func loadAssignments(from defaults: UserDefaults) -> [ShortcutAction: KeyShortcut] {
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([String: KeyShortcut].self, from: data) else {
            // Vanilla / first-startup default: no shortcut keys assigned.
            return [:]
        }
        var result: [ShortcutAction: KeyShortcut] = [:]
        for (rawKey, shortcut) in decoded {
            if let action = ShortcutAction(rawValue: rawKey) {
                result[action] = shortcut
            }
        }
        return result
    }
}

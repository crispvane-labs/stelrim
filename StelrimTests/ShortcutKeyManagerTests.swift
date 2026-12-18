import XCTest
@testable import Stelrim

@MainActor
final class ShortcutKeyManagerTests: XCTestCase {
    func testVanillaStartupHasZeroAssignedShortcuts() {
        let suiteName = "com.crispvanelabs.stelrim.shortcuts.vanilla.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = ShortcutKeyManager(userDefaults: defaults, installEventMonitor: false)
        XCTAssertTrue(manager.assignments.isEmpty)
        for action in ShortcutAction.allCases {
            XCTAssertNil(manager.shortcut(for: action))
            XCTAssertEqual(manager.formattedShortcut(for: action), "Not Assigned")
        }
    }

    func testActionsAreSortedAlphabeticallyAndIncludeRecordingControls() {
        let actions = ShortcutAction.alphabeticalActions
        let names = actions.map(\.displayName)
        let sortedNames = names.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        XCTAssertEqual(names, sortedNames)
        XCTAssertTrue(actions.contains(.startRecording))
        XCTAssertTrue(actions.contains(.pauseResumeRecording))
        XCTAssertTrue(actions.contains(.stopRecording))
    }

    func testAssignPersistConflictReassignAndClearShortcuts() {
        let suiteName = "com.crispvanelabs.stelrim.shortcuts.persist.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = ShortcutKeyManager(userDefaults: defaults, installEventMonitor: false)
        let startShortcut = KeyShortcut(keyCode: 15, keyDisplay: "R", command: true, shift: true)
        let pauseShortcut = KeyShortcut(keyCode: 35, keyDisplay: "P", command: true, shift: true)
        let stopShortcut = KeyShortcut(keyCode: 1, keyDisplay: "S", command: true, shift: true)

        manager.assign(startShortcut, to: .startRecording)
        manager.assign(pauseShortcut, to: .pauseResumeRecording)
        manager.assign(stopShortcut, to: .stopRecording)

        XCTAssertEqual(manager.formattedShortcut(for: .startRecording), "⇧⌘R")

        let reloaded = ShortcutKeyManager(userDefaults: defaults, installEventMonitor: false)
        XCTAssertEqual(reloaded.shortcut(for: .startRecording), startShortcut)
        XCTAssertEqual(reloaded.shortcut(for: .pauseResumeRecording), pauseShortcut)
        XCTAssertEqual(reloaded.shortcut(for: .stopRecording), stopShortcut)

        // Assigning an already-used shortcut cleanly displaces the previous action.
        let displaced = reloaded.assign(startShortcut, to: .toggleSafeZoneGuide)
        XCTAssertEqual(displaced, .startRecording)
        XCTAssertNil(reloaded.shortcut(for: .startRecording))
        XCTAssertEqual(reloaded.shortcut(for: .toggleSafeZoneGuide), startShortcut)

        reloaded.clearShortcut(for: .toggleSafeZoneGuide)
        XCTAssertNil(reloaded.shortcut(for: .toggleSafeZoneGuide))

        reloaded.clearAllShortcuts()
        XCTAssertTrue(reloaded.assignments.isEmpty)
    }
}

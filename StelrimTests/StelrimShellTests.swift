import AppKit
import XCTest
@testable import Stelrim

@MainActor
final class StelrimShellTests: XCTestCase {
    func testThemeManagerPersistsAndTogglesLightDarkMode() {
        let suiteName = "com.crispvanelabs.stelrim.tests.\(UUID().uuidString)"
        guard let defaults = UserDefaults(suiteName: suiteName) else {
            XCTFail("Failed to create isolated UserDefaults suite")
            return
        }
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = AppThemeManager(userDefaults: defaults)
        XCTAssertEqual(manager.preference, .dark)

        manager.toggleLightDarkMode()
        XCTAssertEqual(manager.preference, .light)
        XCTAssertEqual(defaults.string(forKey: AppThemeManager.storageKey), "light")

        let reloaded = AppThemeManager(userDefaults: defaults)
        XCTAssertEqual(reloaded.preference, .light)
    }

    func testTopLevelMenuBarSortsAlphabeticallyAfterAppMenu() {
        let mainMenu = NSMenu(title: "MainMenu")
        let initialTitles = ["Stelrim", "File", "Edit", "View", "Window", "Help", "Settings"]
        for title in initialTitles {
            mainMenu.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: ""))
        }

        MenuBarCoordinator.sortTopLevelMenusAlphabetically(in: mainMenu)

        let sortedTitles = mainMenu.items.map(\.title)
        XCTAssertEqual(sortedTitles.first, "Stelrim")
        XCTAssertTrue(sortedTitles.contains("View"))
        XCTAssertTrue(sortedTitles.contains("File"))
        XCTAssertEqual(Array(sortedTitles.dropFirst()), MenuBarCoordinator.expectedAlphabeticalRowTitles)
    }

    func testHelpMenuTopicsAreAlphabeticalAndExcludeAboutOnMacOS() {
        let topics = MenuBarCoordinator.expectedHelpTopicTitles
        XCTAssertEqual(
            topics,
            [
                "Features and Usage guide",
                "Legal & Licenses",
                "Privacy & Security",
                "Report a Concern",
                "Third Party Notices & Consent"
            ]
        )
        XCTAssertFalse(topics.contains("Shortcut Keys"))
        XCTAssertFalse(topics.contains(where: { $0.localizedCaseInsensitiveContains("About") }))
        XCTAssertFalse(topics.contains(where: { $0.localizedCaseInsensitiveContains("Search Operator") }))
    }
}

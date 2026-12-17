import AppKit
import Foundation

public enum HelpTopic: String, CaseIterable, Identifiable, Sendable {
    case featuresAndUsageGuide = "Features and Usage guide"
    case legalAndLicenses = "Legal & Licenses"
    case privacyAndSecurity = "Privacy & Security"
    case reportAConcern = "Report a Concern"
    case shortcutKeys = "Shortcut Keys"
    case thirdPartyNoticesAndConsent = "Third Party Notices & Consent"

    public var id: String { rawValue }

    public var title: String { rawValue }

    public var summaryBody: String {
        switch self {
        case .featuresAndUsageGuide:
            return """
            Stelrim records native 9:16 vertical videos formatted for YouTube Shorts on macOS.
            • Default recording preset: 1080 × 1920 (H.264 High Profile, Fast Start MP4, AAC-LC 48 kHz) with optional 720p low-bandwidth and 4K (2160 × 3840) H.264/HEVC modes.
            • Selectable camera and microphone inputs (built-in, Continuity Camera, USB webcams, microphones, AirPods, macOS Mic Mode Voice Isolation, and compliant local RTSP/HLS bridge cameras).
            • Bring-Your-Own-Key (BYOK) ordered AI captioning stored strictly in macOS Keychain—always trying Free API keys top-to-bottom first before falling back to Paid API keys—with draggable 4-rounded-corner Light and Dark captions.
            • Choose any destination folder (Documents/Stelrim by default, or iCloud Drive, Google Drive, Dropbox, OneDrive).
            """
        case .legalAndLicenses:
            return """
            Stelrim is an independent macOS application. Source license terms do not grant rights to redistribute the Stelrim name, icon, or store assets as an official release.
            All third-party trademarks (Apple, macOS, YouTube, Amazon Ring, and AI provider marks) belong to their respective owners.
            Nothing in Stelrim limits non-excludable consumer guarantees under applicable law (including the Australian Consumer Law).
            """
        case .privacyAndSecurity:
            return """
            Zero-PII Local-First Architecture:
            • Videos and recordings remain strictly on your Mac or your chosen save folder.
            • No user accounts, analytics, ad tracking, or telemetry.
            • User-supplied AI API keys and network camera credentials are stored exclusively in macOS Keychain (kSecAttrAccessibleWhenUnlockedThisDeviceOnly) and are permanently deleted when removed.
            • Audio is transmitted to a user-selected third-party AI provider only after explicit opt-in consent naming that provider (Apple App Review Guideline 5.1.2(i)), and consent can be revoked at any time in Settings.
            """
        case .reportAConcern:
            return """
            To report a bug, accessibility issue, or security vulnerability:
            • For general issues or feedback, visit the official Stelrim Support page at crispvanelabs.com/stelrim/support.
            • For security vulnerabilities, follow the coordinated disclosure instructions in SECURITY.md (24-hour critical acknowledgement / 72-hour standard response aligned with EU CRA Article 14).
            • Never include API keys or personal data in bug reports.
            """
        case .shortcutKeys:
            return "All Stelrim shortcut keys are listed alphabetically below. On first install, no shortcut keys are assigned until you configure them in Settings → Shortcut Keys…"
        case .thirdPartyNoticesAndConsent:
            return """
            Third-Party AI Data-Sharing Consent (Guideline 5.1.2(i)):
            • Stelrim never sends audio or transcript data to any third-party AI service without your explicit affirmative opt-in consent naming the exact provider.
            • Free API keys are always used first (top-to-bottom), falling back to Paid API keys (top-to-bottom) only when no Free keys succeed or none are configured.
            • Third-party open-source component notices are tracked in THIRD_PARTY_NOTICES.md.
            """
        }
    }
}

public enum MenuBarCoordinator {
    /// Standard top-level menus on the same row as `Help`, sorted alphabetically (empty `View` menu removed).
    public static let expectedAlphabeticalRowTitles: [String] = [
        "Edit",
        "File",
        "Help",
        "Settings",
        "Window"
    ]

    /// Standard Help menu items below the fixed macOS `Search Help` field, sorted alphabetically.
    /// Per macOS guidelines, `About Stelrim` lives under the `Stelrim` application menu (not in `Help`).
    public static let expectedHelpTopicTitles: [String] = HelpTopic.allCases
        .map(\.title)
        .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

    /// Removes the unused empty `View` menu and sorts all top-level menu bar items after index 0 (the application menu) alphabetically.
    @MainActor
    public static func sortTopLevelMenusAlphabetically(in mainMenu: NSMenu) {
        guard mainMenu.items.count > 1 else { return }
        let appMenuItem = mainMenu.items[0]
        let remainingItems = Array(mainMenu.items.dropFirst()).filter {
            $0.title.localizedCaseInsensitiveCompare("View") != .orderedSame
        }
        let sortedRemaining = remainingItems.sorted { lhs, rhs in
            lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
        }

        mainMenu.removeAllItems()
        mainMenu.addItem(appMenuItem)
        for item in sortedRemaining {
            mainMenu.addItem(item)
        }
    }
}

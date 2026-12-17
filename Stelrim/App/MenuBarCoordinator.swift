import AppKit
import Foundation

public enum HelpTopic: String, CaseIterable, Identifiable, Sendable {
    case featuresAndUsageGuide = "Features and Usage guide"
    case insertSearchOperator = "Insert Search Operator"
    case legalAndLicenses = "Legal & Licenses"
    case privacyAndSecurity = "Privacy & Security"
    case reportAConcern = "Report a Concern"
    case searchOperatorReference = "Search Operator & Command Reference"
    case thirdPartyNoticesAndConsent = "Third Party Notices & Consent"

    public var id: String { rawValue }

    public var title: String { rawValue }

    public var summaryBody: String {
        switch self {
        case .featuresAndUsageGuide:
            return """
            Stelrim records native 9:16 vertical videos formatted for YouTube Shorts on macOS.
            • Default recording preset: 1080 × 1920 (H.264 High Profile, Fast Start MP4, AAC-LC 48 kHz) with optional 720p low-bandwidth and 4K (2160 × 3840) H.264/HEVC modes.
            • Selectable camera and microphone inputs (built-in, Continuity Camera, USB webcams, microphones, AirPods, and compliant local RTSP/virtual cameras).
            • Bring-Your-Own-Key (BYOK) ordered AI captioning stored strictly in macOS Keychain with rounded-corner Light and Dark caption themes.
            """
        case .insertSearchOperator:
            return """
            Use these operators in Stelrim's library and caption search bar (Tockslip/Sheafmark style):
            • AND / OR / NOT — combine or exclude terms (e.g., tutorial AND (swift OR macos) NOT draft)
            • "exact phrase" — match an exact spoken phrase in captions
            • lang:en / lang:zh / lang:ko / lang:ja — filter by caption language
            • res:1080p / res:4k / res:720p — filter by vertical resolution
            • fps:30 / fps:60 — filter by frame rate
            • theme:light / theme:dark — filter by caption colour scheme
            • -term — exclude recordings containing a term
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
            • Videos and recordings remain strictly on your Mac.
            • No user accounts, analytics, ad tracking, or telemetry.
            • User-supplied AI API keys are stored exclusively in macOS Keychain (kSecAttrAccessibleWhenUnlockedThisDeviceOnly) and are permanently deleted when removed.
            • Audio is transmitted to a user-selected third-party AI provider only after explicit opt-in consent naming that provider (Apple App Review Guideline 5.1.2(i)), and consent can be revoked at any time in Settings.
            """
        case .reportAConcern:
            return """
            To report a bug, accessibility issue, or security vulnerability:
            • For general issues or feedback, visit the official Stelrim Support page at crispvanelabs.com/stelrim/support.
            • For security vulnerabilities, follow the coordinated disclosure instructions in SECURITY.md (24-hour critical acknowledgement / 72-hour standard response aligned with EU CRA Article 14).
            • Never include API keys or personal data in bug reports.
            """
        case .searchOperatorReference:
            return """
            Boolean & Operator Syntax Reference:
            • Grouping: (termA OR termB) AND termC
            • Exact Match: "welcome back"
            • Prefix Wildcard: record*
            • Exclusion: -blooper or NOT blooper
            • Field Qualifiers: lang:, res:, fps:, date:YYYY-MM-DD, theme:
            """
        case .thirdPartyNoticesAndConsent:
            return """
            Third-Party AI Data-Sharing Consent (Guideline 5.1.2(i)):
            • Stelrim never sends audio or transcript data to any third-party AI service without your explicit affirmative opt-in consent naming the exact provider.
            • You may add free or paid API keys, reorder priority top-to-bottom, delete any key permanently, or revoke AI consent at any time.
            • Third-party open-source component notices are tracked in THIRD_PARTY_NOTICES.md.
            """
        }
    }
}

public enum MenuBarCoordinator {
    /// Standard top-level menus on the same row as `Help`, sorted alphabetically.
    public static let expectedAlphabeticalRowTitles: [String] = [
        "Edit",
        "File",
        "Help",
        "Settings",
        "View",
        "Window"
    ]

    /// Standard Help menu items below the fixed macOS `Search Help` field, sorted alphabetically.
    /// Per macOS guidelines, `About Stelrim` lives under the `Stelrim` application menu (not in `Help`).
    public static let expectedHelpTopicTitles: [String] = HelpTopic.allCases
        .map(\.title)
        .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }

    /// Sorts all top-level menu bar items after index 0 (the application menu) alphabetically.
    @MainActor
    public static func sortTopLevelMenusAlphabetically(in mainMenu: NSMenu) {
        guard mainMenu.items.count > 1 else { return }
        let appMenuItem = mainMenu.items[0]
        let remainingItems = Array(mainMenu.items.dropFirst())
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

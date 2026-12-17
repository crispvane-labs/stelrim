import AppKit
import SwiftUI

public enum AppColorSchemePreference: String, CaseIterable, Sendable {
    case light
    case dark

    public var toggled: AppColorSchemePreference {
        self == .dark ? .light : .dark
    }

    public var displayName: String {
        switch self {
        case .light:
            return "Light Mode"
        case .dark:
            return "Dark Mode"
        }
    }

    public var colorScheme: ColorScheme {
        switch self {
        case .light:
            return .light
        case .dark:
            return .dark
        }
    }

    public var nsAppearanceName: NSAppearance.Name {
        switch self {
        case .light:
            return .aqua
        case .dark:
            return .darkAqua
        }
    }
}

@MainActor
public final class AppThemeManager: ObservableObject {
    public static let storageKey = "stelrim.appearance.preference"

    @Published public private(set) var preference: AppColorSchemePreference

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        if let raw = userDefaults.string(forKey: Self.storageKey),
           let stored = AppColorSchemePreference(rawValue: raw) {
            self.preference = stored
        } else {
            self.preference = .dark
        }
    }

    public func toggleLightDarkMode() {
        setPreference(preference.toggled)
    }

    public func setPreference(_ newPreference: AppColorSchemePreference) {
        preference = newPreference
        userDefaults.set(newPreference.rawValue, forKey: Self.storageKey)
        applyToApplication()
    }

    public func applyToApplication() {
        NSApp?.appearance = NSAppearance(named: preference.nsAppearanceName)
    }
}

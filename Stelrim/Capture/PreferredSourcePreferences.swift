import Foundation

/// Lightweight, Sendable descriptor used by PreferredSourceResolver for pure, testable device selection.
public struct PreferredDeviceCandidate: Equatable, Sendable {
    public let id: String
    public let localizedName: String
    public let isWorking: Bool

    public init(id: String, localizedName: String, isWorking: Bool = true) {
        self.id = id
        self.localizedName = localizedName
        self.isWorking = isWorking
    }
}

/// Pure resolution logic for Preferred Camera & Microphone auto-switching.
public enum PreferredSourceResolver {
    /// Resolves which device ID should be active given the user's preference, current selection,
    /// and currently connected working devices.
    ///
    /// Rules:
    /// 1. When a preference is set (`preferredID != nil`), automatically select that preferred device
    ///    whenever it is connected and working (matching by `uniqueID` first, then by `localizedName`
    ///    in case macOS reassigns a USB/Continuity device ID across reconnects).
    /// 2. If the preferred device is not currently connected/working, keep `currentSelectedID` if it
    ///    is connected and working; otherwise fall back to the first connected working device.
    /// 3. When preference is `No Preference` (`preferredID == nil`), never override a currently
    ///    connected working selection; fall back to the first connected working device only if
    ///    nothing valid is selected.
    public static func resolveTargetDeviceID(
        preferredID: String?,
        preferredName: String?,
        currentSelectedID: String?,
        availableDevices: [PreferredDeviceCandidate]
    ) -> String? {
        let workingDevices = availableDevices.filter(\.isWorking)
        guard !workingDevices.isEmpty else { return nil }

        if let preferredID, !preferredID.isEmpty {
            if let exactMatch = workingDevices.first(where: { $0.id == preferredID }) {
                return exactMatch.id
            }
            if let preferredName, !preferredName.isEmpty,
               let nameMatch = workingDevices.first(where: { $0.localizedName == preferredName }) {
                return nameMatch.id
            }
        }

        if let currentSelectedID,
           workingDevices.contains(where: { $0.id == currentSelectedID }) {
            return currentSelectedID
        }

        return workingDevices.first?.id
    }
}

/// Persists the user's Preferred Camera Source and Preferred Microphone Source locally in UserDefaults.
/// `nil` represents "No Preference".
@MainActor
public final class PreferredSourcePreferences: ObservableObject {
    public static let noPreferenceTag = "__stelrim_no_preference__"
    public static let preferredCameraIDKey = "stelrim.settings.preferredCameraID.v1"
    public static let preferredCameraNameKey = "stelrim.settings.preferredCameraName.v1"
    public static let preferredMicIDKey = "stelrim.settings.preferredMicID.v1"
    public static let preferredMicNameKey = "stelrim.settings.preferredMicName.v1"

    @Published public private(set) var preferredCameraID: String?
    @Published public private(set) var preferredCameraName: String?
    @Published public private(set) var preferredMicrophoneID: String?
    @Published public private(set) var preferredMicrophoneName: String?

    private let userDefaults: UserDefaults

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.preferredCameraID = userDefaults.string(forKey: Self.preferredCameraIDKey)
        self.preferredCameraName = userDefaults.string(forKey: Self.preferredCameraNameKey)
        self.preferredMicrophoneID = userDefaults.string(forKey: Self.preferredMicIDKey)
        self.preferredMicrophoneName = userDefaults.string(forKey: Self.preferredMicNameKey)
    }

    public func setPreferredCamera(id: String?, name: String?) {
        if let id, !id.isEmpty, id != Self.noPreferenceTag {
            preferredCameraID = id
            preferredCameraName = name
            userDefaults.set(id, forKey: Self.preferredCameraIDKey)
            userDefaults.set(name, forKey: Self.preferredCameraNameKey)
        } else {
            preferredCameraID = nil
            preferredCameraName = nil
            userDefaults.removeObject(forKey: Self.preferredCameraIDKey)
            userDefaults.removeObject(forKey: Self.preferredCameraNameKey)
        }
    }

    public func setPreferredMicrophone(id: String?, name: String?) {
        if let id, !id.isEmpty, id != Self.noPreferenceTag {
            preferredMicrophoneID = id
            preferredMicrophoneName = name
            userDefaults.set(id, forKey: Self.preferredMicIDKey)
            userDefaults.set(name, forKey: Self.preferredMicNameKey)
        } else {
            preferredMicrophoneID = nil
            preferredMicrophoneName = nil
            userDefaults.removeObject(forKey: Self.preferredMicIDKey)
            userDefaults.removeObject(forKey: Self.preferredMicNameKey)
        }
    }
}

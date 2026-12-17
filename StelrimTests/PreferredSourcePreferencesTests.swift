import XCTest
@testable import Stelrim

final class PreferredSourcePreferencesTests: XCTestCase {
    @MainActor
    func testDefaultsToNoPreferenceAndPersistsChoices() {
        let suiteName = "com.crispvanelabs.stelrim.prefsources.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let prefs = PreferredSourcePreferences(userDefaults: defaults)
        XCTAssertNil(prefs.preferredCameraID)
        XCTAssertNil(prefs.preferredMicrophoneID)

        prefs.setPreferredCamera(id: "cam-usb-4k", name: "4K Studio Webcam")
        prefs.setPreferredMicrophone(id: "mic-usb-pod", name: "USB Podcast Mic")

        let reloaded = PreferredSourcePreferences(userDefaults: defaults)
        XCTAssertEqual(reloaded.preferredCameraID, "cam-usb-4k")
        XCTAssertEqual(reloaded.preferredCameraName, "4K Studio Webcam")
        XCTAssertEqual(reloaded.preferredMicrophoneID, "mic-usb-pod")
        XCTAssertEqual(reloaded.preferredMicrophoneName, "USB Podcast Mic")

        // Reset back to "No Preference"
        reloaded.setPreferredCamera(id: PreferredSourcePreferences.noPreferenceTag, name: nil)
        reloaded.setPreferredMicrophone(id: nil, name: nil)

        let cleared = PreferredSourcePreferences(userDefaults: defaults)
        XCTAssertNil(cleared.preferredCameraID)
        XCTAssertNil(cleared.preferredCameraName)
        XCTAssertNil(cleared.preferredMicrophoneID)
        XCTAssertNil(cleared.preferredMicrophoneName)
    }

    func testAutoSwitchesToPreferredDeviceWhenConnectedAndWorking() {
        let builtin = PreferredDeviceCandidate(id: "cam-builtin", localizedName: "MacBook Pro Camera", isWorking: true)
        let external = PreferredDeviceCandidate(id: "cam-usb-4k", localizedName: "4K Studio Webcam", isWorking: true)

        let target = PreferredSourceResolver.resolveTargetDeviceID(
            preferredID: "cam-usb-4k",
            preferredName: "4K Studio Webcam",
            currentSelectedID: "cam-builtin",
            availableDevices: [builtin, external]
        )
        XCTAssertEqual(target, "cam-usb-4k")
    }

    func testFallsBackToCurrentWorkingDeviceWhenPreferredIsDisconnectedOrSuspended() {
        let builtin = PreferredDeviceCandidate(id: "cam-builtin", localizedName: "MacBook Pro Camera", isWorking: true)
        let suspendedExternal = PreferredDeviceCandidate(id: "cam-usb-4k", localizedName: "4K Studio Webcam", isWorking: false)

        let target = PreferredSourceResolver.resolveTargetDeviceID(
            preferredID: "cam-usb-4k",
            preferredName: "4K Studio Webcam",
            currentSelectedID: "cam-builtin",
            availableDevices: [builtin, suspendedExternal]
        )
        XCTAssertEqual(target, "cam-builtin")
    }

    func testNoPreferenceKeepsCurrentlySelectedWorkingDevice() {
        let builtin = PreferredDeviceCandidate(id: "mic-builtin", localizedName: "MacBook Pro Microphone", isWorking: true)
        let usbMic = PreferredDeviceCandidate(id: "mic-usb", localizedName: "USB Mic", isWorking: true)

        let target = PreferredSourceResolver.resolveTargetDeviceID(
            preferredID: nil,
            preferredName: nil,
            currentSelectedID: "mic-usb",
            availableDevices: [builtin, usbMic]
        )
        XCTAssertEqual(target, "mic-usb")
    }

    func testMatchesByLocalizedNameIfUSBDeviceIDChangesOnReconnect() {
        let builtin = PreferredDeviceCandidate(id: "mic-builtin", localizedName: "MacBook Pro Microphone", isWorking: true)
        let reconnectedUSB = PreferredDeviceCandidate(id: "mic-usb-new-port", localizedName: "USB Podcast Mic", isWorking: true)

        let target = PreferredSourceResolver.resolveTargetDeviceID(
            preferredID: "mic-usb-old-port",
            preferredName: "USB Podcast Mic",
            currentSelectedID: "mic-builtin",
            availableDevices: [builtin, reconnectedUSB]
        )
        XCTAssertEqual(target, "mic-usb-new-port")
    }
}

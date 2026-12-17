import AppKit
import AVFoundation
import Foundation

public struct MicrophoneDeviceInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let localizedName: String
    public let modelID: String

    public init(id: String, localizedName: String, modelID: String) {
        self.id = id
        self.localizedName = localizedName
        self.modelID = modelID
    }

    public init(device: AVCaptureDevice) {
        self.id = device.uniqueID
        self.localizedName = device.localizedName
        self.modelID = device.modelID
    }
}

public enum MicrophoneAuthorizationState: Equatable, Sendable {
    case notDetermined
    case authorized
    case denied
    case restricted

    public init(avStatus: AVAuthorizationStatus) {
        switch avStatus {
        case .notDetermined:
            self = .notDetermined
        case .authorized:
            self = .authorized
        case .denied:
            self = .denied
        case .restricted:
            self = .restricted
        @unknown default:
            self = .denied
        }
    }
}

@MainActor
public final class MicrophoneDiscoveryService: ObservableObject {
    @Published public private(set) var microphones: [MicrophoneDeviceInfo] = []
    @Published public private(set) var authorizationState: MicrophoneAuthorizationState

    nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

    public init() {
        self.authorizationState = MicrophoneAuthorizationState(
            avStatus: AVCaptureDevice.authorizationStatus(for: .audio)
        )
        refreshMicrophones()
        startObservingHardwareChanges()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func requestAccessIfNeeded() async -> Bool {
        let current = AVCaptureDevice.authorizationStatus(for: .audio)
        authorizationState = MicrophoneAuthorizationState(avStatus: current)

        switch current {
        case .authorized:
            refreshMicrophones()
            return true
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .audio)
            authorizationState = granted ? .authorized : .denied
            if granted {
                refreshMicrophones()
            }
            return granted
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    public func refreshMicrophones() {
        let deviceTypes: [AVCaptureDevice.DeviceType] = [
            .microphone,
            .external
        ]
        let session = AVCaptureDevice.DiscoverySession(
            deviceTypes: deviceTypes,
            mediaType: .audio,
            position: .unspecified
        )
        microphones = session.devices.map(MicrophoneDeviceInfo.init(device:))
    }

    public func openSystemMicrophonePrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone") {
            NSWorkspace.shared.open(url)
        }
    }

    private func startObservingHardwareChanges() {
        let center = NotificationCenter.default
        let connected = center.addObserver(
            forName: AVCaptureDevice.wasConnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshMicrophones()
            }
        }
        let disconnected = center.addObserver(
            forName: AVCaptureDevice.wasDisconnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshMicrophones()
            }
        }
        observers = [connected, disconnected]
    }
}

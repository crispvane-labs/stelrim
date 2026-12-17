import AVFoundation
import Foundation

public struct CameraDeviceInfo: Identifiable, Equatable, Sendable {
    public let id: String
    public let localizedName: String
    public let modelID: String
    public let isContinuityCamera: Bool

    public init(id: String, localizedName: String, modelID: String, isContinuityCamera: Bool) {
        self.id = id
        self.localizedName = localizedName
        self.modelID = modelID
        self.isContinuityCamera = isContinuityCamera
    }

    public init(device: AVCaptureDevice) {
        self.id = device.uniqueID
        self.localizedName = device.localizedName
        self.modelID = device.modelID
        self.isContinuityCamera = (device.deviceType == .continuityCamera)
    }
}

public enum CameraAuthorizationState: Equatable, Sendable {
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
public final class CameraDiscoveryService: ObservableObject {
    @Published public private(set) var cameras: [CameraDeviceInfo] = []
    @Published public private(set) var authorizationState: CameraAuthorizationState

    nonisolated(unsafe) private var observers: [NSObjectProtocol] = []

    public init() {
        self.authorizationState = CameraAuthorizationState(
            avStatus: AVCaptureDevice.authorizationStatus(for: .video)
        )
        refreshCameras()
        startObservingHardwareChanges()
    }

    deinit {
        for observer in observers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    public func requestAccessIfNeeded() async -> Bool {
        let current = AVCaptureDevice.authorizationStatus(for: .video)
        authorizationState = CameraAuthorizationState(avStatus: current)

        switch current {
        case .authorized:
            refreshCameras()
            return true
        case .notDetermined:
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            authorizationState = granted ? .authorized : .denied
            if granted {
                refreshCameras()
            }
            return granted
        case .denied, .restricted:
            return false
        @unknown default:
            return false
        }
    }

    public func refreshCameras() {
        let deviceTypes: [AVCaptureDevice.DeviceType] = [
            .builtInWideAngleCamera,
            .continuityCamera,
            .external
        ]
        let session = AVCaptureDevice.DiscoverySession(
            deviceTypes: deviceTypes,
            mediaType: .video,
            position: .unspecified
        )
        cameras = session.devices.map(CameraDeviceInfo.init(device:))
    }

    public func captureDevice(for id: String) -> AVCaptureDevice? {
        AVCaptureDevice(uniqueID: id)
    }

    private func startObservingHardwareChanges() {
        let center = NotificationCenter.default
        let connected = center.addObserver(
            forName: AVCaptureDevice.wasConnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshCameras()
            }
        }
        let disconnected = center.addObserver(
            forName: AVCaptureDevice.wasDisconnectedNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.refreshCameras()
            }
        }
        observers = [connected, disconnected]
    }
}

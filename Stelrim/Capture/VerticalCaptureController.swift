import AppKit
@preconcurrency import AVFoundation
import Combine
import CoreImage
import Foundation
import os
import UniformTypeIdentifiers

/// Thread-safe video + 48 kHz AAC audio writer with seamless Pause/Resume CMTime offset tracking.
private final class VerticalMP4WriterEngine: @unchecked Sendable {
    private let writerQueue = DispatchQueue(label: "com.crispvanelabs.stelrim.writerQueue", qos: .userInitiated)
    private let assetWriter: AVAssetWriter
    private let videoInput: AVAssetWriterInput
    private let audioInput: AVAssetWriterInput?
    private let pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor
    private let ciContext: CIContext
    private let targetSize: CGSize
    private var hasStartedSession = false
    private var sessionStartTime: CMTime = .invalid
    private var isPaused = false
    private var pauseStartTime: CMTime = .invalid
    private var totalPausedDuration: CMTime = .zero
    private var isFinishing = false
    /// First unrecoverable writer error. Lock-protected so the main actor can poll it without
    /// waiting behind an in-flight frame render on `writerQueue`.
    private let failureBox = OSAllocatedUnfairLock<(any Error)?>(initialState: nil)
    let tempOutputURL: URL

    /// Non-nil once the writer has failed (disk full, encoder error, destination volume removed).
    var currentFailure: (any Error)? {
        failureBox.withLock { $0 }
    }

    private static func makeError(_ code: Int, _ message: String) -> NSError {
        NSError(
            domain: "com.crispvanelabs.stelrim.capture",
            code: code,
            userInfo: [NSLocalizedDescriptionKey: message]
        )
    }

    /// Records the first failure only. Must be called on `writerQueue`.
    private func recordFailure(fallbackCode: Int, fallbackMessage: String) {
        let error: any Error = assetWriter.error ?? Self.makeError(fallbackCode, fallbackMessage)
        failureBox.withLock { stored in
            if stored == nil {
                stored = error
            }
        }
    }

    init(
        outputURL: URL,
        videoSettings: VideoRecordingSettings,
        audioSettings: AudioCaptureSettings?,
        includeAudio: Bool
    ) throws {
        self.tempOutputURL = outputURL
        self.targetSize = videoSettings.resolution.dimensions
        self.ciContext = CIContext(options: [.useSoftwareRenderer: false])

        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true

        let vInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: videoSettings.makeAVVideoOutputSettings()
        )
        vInput.expectsMediaDataInRealTime = true

        let sourcePixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: videoSettings.resolution.width,
            kCVPixelBufferHeightKey as String: videoSettings.resolution.height,
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: vInput,
            sourcePixelBufferAttributes: sourcePixelBufferAttributes
        )

        guard writer.canAdd(vInput) else {
            throw NSError(
                domain: "com.crispvanelabs.stelrim.capture",
                code: 1001,
                userInfo: [NSLocalizedDescriptionKey: "Unable to attach video input to MP4 writer."]
            )
        }
        writer.add(vInput)

        var aInput: AVAssetWriterInput?
        if includeAudio, let audioSettings {
            let candidateAudio = AVAssetWriterInput(
                mediaType: .audio,
                outputSettings: audioSettings.makeAVAudioOutputSettings()
            )
            candidateAudio.expectsMediaDataInRealTime = true
            if writer.canAdd(candidateAudio) {
                writer.add(candidateAudio)
                aInput = candidateAudio
            }
        }

        self.assetWriter = writer
        self.videoInput = vInput
        self.audioInput = aInput
        self.pixelBufferAdaptor = adaptor
    }

    func setPaused(_ paused: Bool) {
        writerQueue.sync {
            guard !isFinishing, paused != isPaused else { return }
            isPaused = paused
            if !paused {
                // Pause delta will be computed on the first resumed video frame.
            }
        }
    }

    func appendVideo(sampleBuffer: CMSampleBuffer) {
        writerQueue.sync {
            guard !isFinishing else { return }
            guard let sourcePixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let rawPTS = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

            if isPaused {
                if !pauseStartTime.isValid {
                    pauseStartTime = rawPTS
                }
                return
            } else if pauseStartTime.isValid {
                let delta = CMTimeSubtract(rawPTS, pauseStartTime)
                if delta.isValid && CMTimeCompare(delta, .zero) > 0 {
                    totalPausedDuration = CMTimeAdd(totalPausedDuration, delta)
                }
                pauseStartTime = .invalid
            }

            let adjustedPTS = CMTimeSubtract(rawPTS, totalPausedDuration)

            if !hasStartedSession {
                // `startWriting()` raises an Objective-C exception when called on a writer whose
                // status is no longer `.unknown`, so a failed start must never be retried.
                guard currentFailure == nil, assetWriter.status == .unknown else { return }
                guard assetWriter.startWriting() else {
                    recordFailure(fallbackCode: 1004, fallbackMessage: "Unable to start the MP4 writer.")
                    return
                }
                assetWriter.startSession(atSourceTime: adjustedPTS)
                sessionStartTime = adjustedPTS
                hasStartedSession = true
            }

            guard assetWriter.status == .writing else {
                recordFailure(fallbackCode: 1005, fallbackMessage: "The MP4 writer stopped unexpectedly.")
                return
            }

            guard videoInput.isReadyForMoreMediaData,
                  let pool = pixelBufferAdaptor.pixelBufferPool else {
                return
            }

            var outputBuffer: CVPixelBuffer?
            let status = CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &outputBuffer)
            guard status == kCVReturnSuccess, let destinationBuffer = outputBuffer else { return }

            let sourceImage = CIImage(cvPixelBuffer: sourcePixelBuffer)
            let cropRect = VerticalCropCalculator.centerCropRect(for: sourceImage.extent.size)
            guard cropRect.width > 0, cropRect.height > 0 else { return }

            let cropped = sourceImage
                .cropped(to: cropRect)
                .transformed(by: CGAffineTransform(translationX: -cropRect.origin.x, y: -cropRect.origin.y))

            let scaleX = targetSize.width / cropRect.width
            let scaleY = targetSize.height / cropRect.height
            let scaled = cropped.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))

            let rec709 = CGColorSpace(name: CGColorSpace.itur_709) ?? CGColorSpaceCreateDeviceRGB()
            ciContext.render(
                scaled,
                to: destinationBuffer,
                bounds: CGRect(origin: .zero, size: targetSize),
                colorSpace: rec709
            )

            if !pixelBufferAdaptor.append(destinationBuffer, withPresentationTime: adjustedPTS) {
                recordFailure(fallbackCode: 1006, fallbackMessage: "Could not write a video frame.")
            }
        }
    }

    func appendAudio(sampleBuffer: CMSampleBuffer) {
        writerQueue.sync {
            guard !isFinishing,
                  hasStartedSession,
                  assetWriter.status == .writing,
                  let audioInput,
                  audioInput.isReadyForMoreMediaData else {
                return
            }

            let rawPTS = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            if isPaused {
                if !pauseStartTime.isValid, rawPTS.isValid {
                    pauseStartTime = rawPTS
                }
                return
            } else if pauseStartTime.isValid, rawPTS.isValid {
                let delta = CMTimeSubtract(rawPTS, pauseStartTime)
                if delta.isValid && CMTimeCompare(delta, .zero) > 0 {
                    totalPausedDuration = CMTimeAdd(totalPausedDuration, delta)
                }
                pauseStartTime = .invalid
            }

            let bufferToAppend: CMSampleBuffer
            if CMTimeCompare(totalPausedDuration, .zero) > 0,
               let shifted = Self.offsetSampleBuffer(sampleBuffer, by: CMTimeMultiply(totalPausedDuration, multiplier: -1)) {
                bufferToAppend = shifted
            } else {
                bufferToAppend = sampleBuffer
            }

            let pts = CMSampleBufferGetPresentationTimeStamp(bufferToAppend)
            guard pts.isValid, sessionStartTime.isValid, CMTimeCompare(pts, sessionStartTime) >= 0 else {
                return
            }

            if !audioInput.append(bufferToAppend) {
                recordFailure(fallbackCode: 1007, fallbackMessage: "Could not write an audio buffer.")
            }
        }
    }

    func finish() async -> Result<URL, Error> {
        let readyToFinish: Bool = writerQueue.sync {
            isFinishing = true
            guard hasStartedSession, assetWriter.status == .writing else {
                if assetWriter.status == .unknown || assetWriter.status == .writing {
                    assetWriter.cancelWriting()
                }
                return false
            }
            videoInput.markAsFinished()
            audioInput?.markAsFinished()
            return true
        }

        guard readyToFinish else {
            return .failure(currentFailure ?? assetWriter.error ?? Self.makeError(1002, "No video frames were captured."))
        }

        return await withCheckedContinuation { continuation in
            // Strong capture: the continuation must be resumed exactly once on every path.
            assetWriter.finishWriting { [self] in
                if self.assetWriter.status == .completed {
                    continuation.resume(returning: .success(self.tempOutputURL))
                } else {
                    let error = self.assetWriter.error ?? NSError(
                        domain: "com.crispvanelabs.stelrim.capture",
                        code: 1003,
                        userInfo: [NSLocalizedDescriptionKey: "MP4 export failed."]
                    )
                    continuation.resume(returning: .failure(error))
                }
            }
        }
    }

    func cancelAndCleanup() {
        writerQueue.sync {
            isFinishing = true
            if assetWriter.status == .writing {
                assetWriter.cancelWriting()
            }
        }
        try? FileManager.default.removeItem(at: tempOutputURL)
    }

    private static func offsetSampleBuffer(_ sampleBuffer: CMSampleBuffer, by offset: CMTime) -> CMSampleBuffer? {
        var count: CMItemCount = 0
        guard CMSampleBufferGetSampleTimingInfoArray(sampleBuffer, entryCount: 0, arrayToFill: nil, entriesNeededOut: &count) == noErr,
              count > 0 else {
            return nil
        }
        var timingInfos = Array(repeating: CMSampleTimingInfo(), count: count)
        guard CMSampleBufferGetSampleTimingInfoArray(sampleBuffer, entryCount: count, arrayToFill: &timingInfos, entriesNeededOut: &count) == noErr else {
            return nil
        }
        for i in 0..<count {
            if timingInfos[i].presentationTimeStamp.isValid {
                timingInfos[i].presentationTimeStamp = CMTimeAdd(timingInfos[i].presentationTimeStamp, offset)
            }
            if timingInfos[i].decodeTimeStamp.isValid {
                timingInfos[i].decodeTimeStamp = CMTimeAdd(timingInfos[i].decodeTimeStamp, offset)
            }
        }
        var copy: CMSampleBuffer?
        let status = CMSampleBufferCreateCopyWithNewTiming(
            allocator: kCFAllocatorDefault,
            sampleBuffer: sampleBuffer,
            sampleTimingEntryCount: count,
            sampleTimingArray: &timingInfos,
            sampleBufferOut: &copy
        )
        return status == noErr ? copy : nil
    }
}

private final class CaptureSampleBufferDelegate: NSObject,
    AVCaptureVideoDataOutputSampleBufferDelegate,
    AVCaptureAudioDataOutputSampleBufferDelegate,
    @unchecked Sendable
{
    private struct SharedState {
        var writer: VerticalMP4WriterEngine?
        var isAudioMuted = false
    }

    /// Read on the video queue and the audio queue, written from the main actor.
    private let shared = OSAllocatedUnfairLock(initialState: SharedState())

    var activeWriter: VerticalMP4WriterEngine? {
        get { shared.withLock { $0.writer } }
        set { shared.withLock { $0.writer = newValue } }
    }

    var isAudioMuted: Bool {
        get { shared.withLock { $0.isAudioMuted } }
        set { shared.withLock { $0.isAudioMuted = newValue } }
    }

    /// Assigned once before the capture session starts; never mutated afterwards.
    var onAudioLevelUpdate: (@Sendable (Double) -> Void)?
    /// Touched only on the audio delegate queue.
    private var lastMeterUpdate: CFAbsoluteTime = 0

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if output is AVCaptureVideoDataOutput {
            activeWriter?.appendVideo(sampleBuffer: sampleBuffer)
        } else if output is AVCaptureAudioDataOutput {
            let (writer, muted) = shared.withLock { ($0.writer, $0.isAudioMuted) }
            let now = CFAbsoluteTimeGetCurrent()
            if now - lastMeterUpdate >= 0.06 {
                lastMeterUpdate = now
                let level = muted ? 0.0 : AudioLevelCalculator.normalizedLevel(from: sampleBuffer)
                onAudioLevelUpdate?(level)
            }

            if !muted {
                writer?.appendAudio(sampleBuffer: sampleBuffer)
            }
        }
    }
}

@MainActor
public final class VerticalCaptureController: ObservableObject {
    private static let selectedCameraKey = "stelrim.capture.cameraID.v1"
    private static let selectedMicKey = "stelrim.capture.micID.v1"
    private static let resolutionKey = "stelrim.capture.resolution.v1"
    private static let frameRateKey = "stelrim.capture.fps.v1"
    private static let codecKey = "stelrim.capture.codec.v1"
    private static let safeZoneKey = "stelrim.capture.safeZone.v1"
    private static let audioChannelKey = "stelrim.audio.channelMode.v1"
    private static let audioMutedKey = "stelrim.audio.muted.v1"

    public let session = AVCaptureSession()
    public let discoveryService = CameraDiscoveryService()
    public let microphoneDiscoveryService = MicrophoneDiscoveryService()
    public let saveDestinationManager = SaveDestinationManager()
    public let preferredSources: PreferredSourcePreferences

    @Published public var selectedCameraID: String? {
        didSet { userDefaults.set(selectedCameraID, forKey: Self.selectedCameraKey) }
    }
    @Published public var selectedMicrophoneID: String? {
        didSet { userDefaults.set(selectedMicrophoneID, forKey: Self.selectedMicKey) }
    }
    @Published public var settings: VideoRecordingSettings {
        didSet {
            userDefaults.set(settings.resolution.rawValue, forKey: Self.resolutionKey)
            userDefaults.set(settings.frameRate.rawValue, forKey: Self.frameRateKey)
            userDefaults.set(settings.codec.rawValue, forKey: Self.codecKey)
        }
    }
    @Published public var audioSettings: AudioCaptureSettings {
        didSet {
            userDefaults.set(audioSettings.channelMode.rawValue, forKey: Self.audioChannelKey)
            userDefaults.set(audioSettings.isMuted, forKey: Self.audioMutedKey)
            let muted = audioSettings.isMuted
            sampleDelegate.isAudioMuted = muted
            if muted {
                liveAudioLevel = 0.0
            }
        }
    }
    @Published public var showSafeZoneGuides: Bool {
        didSet { userDefaults.set(showSafeZoneGuides, forKey: Self.safeZoneKey) }
    }
    @Published public private(set) var activeMicModeName: String = VerticalCaptureController.currentMicModeName()
    @Published public private(set) var activeThumbsReactionSymbol: String?
    @Published public private(set) var liveAudioLevel: Double = 0.0
    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var isPaused: Bool = false
    @Published public private(set) var elapsedSeconds: TimeInterval = 0
    @Published public private(set) var statusMessage: String = "Select a camera to begin."
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var lastSavedVideoURL: URL?

    private let userDefaults: UserDefaults
    private let captureQueue = DispatchQueue(label: "com.crispvanelabs.stelrim.captureQueue", qos: .userInitiated)
    private let audioQueue = DispatchQueue(label: "com.crispvanelabs.stelrim.audioQueue", qos: .userInitiated)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    private let sampleDelegate = CaptureSampleBufferDelegate()
    private var activeWriter: VerticalMP4WriterEngine?
    private var recordingTimer: Timer?
    private var accumulatedActiveSeconds: TimeInterval = 0
    private var currentSegmentStartDate: Date?
    private var cancellables: Set<AnyCancellable> = []
    private var reactionObservation: NSKeyValueObservation?
    private var hasBootstrappedSession = false
    private var hasCleanedOrphanedTempFiles = false
    private static let tempFilePrefix = "stelrim-temp-"

    public init(userDefaults: UserDefaults = .standard) {
        self.userDefaults = userDefaults
        self.preferredSources = PreferredSourcePreferences(userDefaults: userDefaults)

        let savedRes = userDefaults.string(forKey: Self.resolutionKey).flatMap(VideoResolutionPreset.init(rawValue:)) ?? .p1080
        let savedFPSRaw = userDefaults.integer(forKey: Self.frameRateKey)
        let savedFPS = VideoFrameRate(rawValue: savedFPSRaw) ?? .fps30
        let savedCodec = userDefaults.string(forKey: Self.codecKey).flatMap(VideoCodecOption.init(rawValue:)) ?? .h264
        self.settings = VideoRecordingSettings(resolution: savedRes, frameRate: savedFPS, codec: savedCodec)

        let savedChannel = userDefaults.string(forKey: Self.audioChannelKey).flatMap(AudioChannelMode.init(rawValue:)) ?? .stereo
        let savedMuted = userDefaults.bool(forKey: Self.audioMutedKey)
        self.audioSettings = AudioCaptureSettings(channelMode: savedChannel, isMuted: savedMuted)

        if userDefaults.object(forKey: Self.safeZoneKey) != nil {
            self.showSafeZoneGuides = userDefaults.bool(forKey: Self.safeZoneKey)
        } else {
            self.showSafeZoneGuides = true
        }

        self.selectedCameraID = userDefaults.string(forKey: Self.selectedCameraKey)
        self.selectedMicrophoneID = userDefaults.string(forKey: Self.selectedMicKey)
        self.sampleDelegate.isAudioMuted = savedMuted

        self.sampleDelegate.onAudioLevelUpdate = { [weak self] level in
            Task { @MainActor [weak self] in
                self?.liveAudioLevel = level
            }
        }

        bindAutoSwitchObservers()
        bindCaptureFailureObservers()
    }

    /// Stops and saves the take when the recording camera disappears, and surfaces session runtime errors,
    /// instead of leaving the UI "recording" with no frames arriving.
    private func bindCaptureFailureObservers() {
        NotificationCenter.default.publisher(for: AVCaptureDevice.wasDisconnectedNotification)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self, self.isRecording,
                      let disconnectedID = (notification.object as? AVCaptureDevice)?.uniqueID,
                      disconnectedID == self.selectedCameraID else {
                    return
                }
                Task { @MainActor [weak self] in
                    await self?.stopRecordingAndSave()
                    self?.errorMessage = "The camera was disconnected, so the recording was stopped and saved."
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: AVCaptureSession.wasInterruptedNotification, object: session)
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self else { return }
                if self.isRecording {
                    Task { @MainActor [weak self] in
                        await self?.stopRecordingAndSave()
                        self?.errorMessage = "Capture session was interrupted, so the recording was stopped and saved."
                    }
                } else {
                    self.statusMessage = "Camera session interrupted."
                }
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification, object: session)
            .receive(on: RunLoop.main)
            .sink { [weak self] notification in
                guard let self else { return }
                let description = (notification.userInfo?[AVCaptureSessionErrorKey] as? NSError)?.localizedDescription
                    ?? "Unknown capture error."
                if self.isRecording {
                    Task { @MainActor [weak self] in
                        await self?.stopRecordingAndSave()
                        self?.errorMessage = "Capture session error (\(description)). The recording was stopped and saved."
                    }
                } else {
                    self.errorMessage = "Capture session error: \(description)"
                }
            }
            .store(in: &cancellables)
    }

    /// Releases the camera and microphone while no window is showing the preview (privacy indicator off).
    /// A recording in progress is never interrupted.
    public func suspendPreviewIfIdle() {
        guard !isRecording else { return }
        let session = self.session
        captureQueue.async {
            if session.isRunning {
                session.stopRunning()
            }
        }
    }

    /// Removes recordings abandoned in the sandbox temporary directory by a crash or force quit.
    private func cleanOrphanedTempFilesOnce() {
        guard !hasCleanedOrphanedTempFiles, !isRecording else { return }
        hasCleanedOrphanedTempFiles = true
        let fileManager = FileManager.default
        let cutoff = Date().addingTimeInterval(-24 * 60 * 60)
        guard let entries = try? fileManager.contentsOfDirectory(
            at: fileManager.temporaryDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey]
        ) else {
            return
        }
        for url in entries where url.lastPathComponent.hasPrefix(Self.tempFilePrefix) && url.pathExtension == "mp4" {
            let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
            if let modified, modified < cutoff {
                try? fileManager.removeItem(at: url)
            }
        }
    }

    private func bindAutoSwitchObservers() {
        discoveryService.$cameras
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyPreferredCameraIfAvailable(forceConfigure: false)
            }
            .store(in: &cancellables)

        microphoneDiscoveryService.$microphones
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyPreferredMicrophoneIfAvailable(forceConfigure: false)
            }
            .store(in: &cancellables)

        preferredSources.$preferredCameraID
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyPreferredCameraIfAvailable(forceConfigure: false)
            }
            .store(in: &cancellables)

        preferredSources.$preferredMicrophoneID
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyPreferredMicrophoneIfAvailable(forceConfigure: false)
            }
            .store(in: &cancellables)
    }

    private func isCaptureDeviceWorking(_ uniqueID: String) -> Bool {
        guard let device = AVCaptureDevice(uniqueID: uniqueID) else { return false }
        return device.isConnected && !device.isSuspended
    }

    public func applyPreferredCameraIfAvailable(forceConfigure: Bool = false) {
        guard hasBootstrappedSession, !isRecording else { return }
        guard discoveryService.authorizationState == .authorized else { return }

        let candidates = discoveryService.cameras.map { cam in
            PreferredDeviceCandidate(
                id: cam.id,
                localizedName: cam.localizedName,
                isWorking: isCaptureDeviceWorking(cam.id)
            )
        }

        guard let targetID = PreferredSourceResolver.resolveTargetDeviceID(
            preferredID: preferredSources.preferredCameraID,
            preferredName: preferredSources.preferredCameraName,
            currentSelectedID: selectedCameraID,
            availableDevices: candidates
        ) else {
            statusMessage = "No camera detected. Connect a webcam or iPhone Continuity Camera."
            return
        }

        if forceConfigure || targetID != selectedCameraID {
            selectedCameraID = targetID
            configureVideoInput(for: targetID)
        }
    }

    public func applyPreferredMicrophoneIfAvailable(forceConfigure: Bool = false) {
        guard hasBootstrappedSession, !isRecording else { return }
        guard microphoneDiscoveryService.authorizationState == .authorized else { return }

        let candidates = microphoneDiscoveryService.microphones.map { mic in
            PreferredDeviceCandidate(
                id: mic.id,
                localizedName: mic.localizedName,
                isWorking: isCaptureDeviceWorking(mic.id)
            )
        }

        guard let targetID = PreferredSourceResolver.resolveTargetDeviceID(
            preferredID: preferredSources.preferredMicrophoneID,
            preferredName: preferredSources.preferredMicrophoneName,
            currentSelectedID: selectedMicrophoneID,
            availableDevices: candidates
        ) else {
            return
        }

        if forceConfigure || targetID != selectedMicrophoneID {
            selectedMicrophoneID = targetID
            configureAudioInput(for: targetID)
        }
    }

    private static func currentMicModeName() -> String {
        switch AVCaptureDevice.activeMicrophoneMode {
        case .voiceIsolation:
            return "Voice Isolation"
        case .wideSpectrum:
            return "Wide Spectrum"
        case .standard:
            return "Standard"
        @unknown default:
            return "Standard"
        }
    }

    public func refreshMicMode() {
        activeMicModeName = Self.currentMicModeName()
    }

    public func bootstrapCameraSession() async {
        errorMessage = nil
        hasBootstrappedSession = true
        cleanOrphanedTempFilesOnce()
        refreshMicMode()

        let cameraAuthorized = await discoveryService.requestAccessIfNeeded()
        let micAuthorized = await microphoneDiscoveryService.requestAccessIfNeeded()

        if !cameraAuthorized {
            statusMessage = "Camera access is required for live 9:16 preview."
            errorMessage = "Camera permission denied. Enable Stelrim under System Settings > Privacy & Security > Camera."
        } else {
            applyPreferredCameraIfAvailable(forceConfigure: true)
        }

        if micAuthorized {
            applyPreferredMicrophoneIfAvailable(forceConfigure: true)
        }
        refreshMicMode()
    }

    public func forceReloadCaptureSession() async {
        guard !isRecording else { return }
        let session = self.session
        captureQueue.sync {
            if session.isRunning {
                session.stopRunning()
            }
        }
        discoveryService.refreshCameras()
        microphoneDiscoveryService.refreshMicrophones()
        await bootstrapCameraSession()
    }

    private func observeReactions(for cameraID: String) {
        reactionObservation?.invalidate()
        reactionObservation = nil
        activeThumbsReactionSymbol = nil

        guard let device = AVCaptureDevice(uniqueID: cameraID) else { return }
        reactionObservation = device.observe(\.reactionEffectsInProgress, options: [.initial, .new]) { [weak self] dev, _ in
            let active = dev.reactionEffectsInProgress
            let symbol: String?
            if active.contains(where: { $0.reactionType == .thumbsUp }) {
                symbol = "👍"
            } else if active.contains(where: { $0.reactionType == .thumbsDown }) {
                symbol = "👎"
            } else {
                symbol = nil
            }
            Task { @MainActor [weak self] in
                self?.activeThumbsReactionSymbol = symbol
            }
        }
    }

    public func selectCamera(_ cameraID: String) {
        guard !isRecording else { return }
        selectedCameraID = cameraID
        configureVideoInput(for: cameraID)
    }

    public func reapplyFrameRate() {
        guard !isRecording, let cameraID = selectedCameraID else { return }
        let targetFPS = settings.frameRate.rawValue
        let desiredShortSide = settings.resolution.height
        captureQueue.async {
            guard let device = AVCaptureDevice(uniqueID: cameraID) else { return }
            Self.applyFormatAndFrameRate(targetFPS: targetFPS, desiredSourceHeight: desiredShortSide, to: device)
        }
    }

    /// Selects the best camera format supporting `targetFPS` (preferring native 4K/1080p capture without unnecessary downscaling)
    /// and sets a fixed frame duration only while the device configuration lock is actually held.
    nonisolated private static func applyFormatAndFrameRate(
        targetFPS: Int,
        desiredSourceHeight: Int,
        to device: AVCaptureDevice
    ) {
        do {
            try device.lockForConfiguration()
        } catch {
            return
        }
        defer { device.unlockForConfiguration() }

        let matchingFormats = device.formats.filter { format in
            let mediaSubType = CMFormatDescriptionGetMediaSubType(format.formatDescription)
            guard mediaSubType != kCVPixelFormatType_422YpCbCr8_yuvs else { return true }
            return format.videoSupportedFrameRateRanges.contains { range in
                Double(targetFPS) >= range.minFrameRate && Double(targetFPS) <= range.maxFrameRate
            }
        }

        // For 9:16 vertical crop from a landscape camera, source height bounds vertical resolution (e.g. 2160h for 4K, 1080h for 1080p).
        let targetCaptureHeight = min(desiredSourceHeight, 2160)
        let bestFormat = matchingFormats.max { lhs, rhs in
            let lhsDim = CMVideoFormatDescriptionGetDimensions(lhs.formatDescription)
            let rhsDim = CMVideoFormatDescriptionGetDimensions(rhs.formatDescription)
            let lhsMeets = Int(lhsDim.height) >= targetCaptureHeight
            let rhsMeets = Int(rhsDim.height) >= targetCaptureHeight
            if lhsMeets != rhsMeets {
                return !lhsMeets && rhsMeets
            }
            if lhsMeets && rhsMeets {
                // Both meet target height -> prefer the smallest format that still meets target to avoid wasted bandwidth.
                return (Int(lhsDim.width) * Int(lhsDim.height)) > (Int(rhsDim.width) * Int(rhsDim.height))
            }
            return (Int(lhsDim.width) * Int(lhsDim.height)) < (Int(rhsDim.width) * Int(rhsDim.height))
        }

        if let bestFormat, bestFormat != device.activeFormat {
            device.activeFormat = bestFormat
        }

        let desiredDuration = CMTime(value: 1, timescale: CMTimeScale(targetFPS))
        let supportsRate = device.activeFormat.videoSupportedFrameRateRanges.contains { range in
            Double(targetFPS) >= range.minFrameRate && Double(targetFPS) <= range.maxFrameRate
        }
        if supportsRate {
            device.activeVideoMinFrameDuration = desiredDuration
            device.activeVideoMaxFrameDuration = desiredDuration
        }
    }

    public func teardownOnTermination() {
        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        isPaused = false
        let unfinishedWriter = activeWriter
        activeWriter = nil
        let session = self.session
        sampleDelegate.activeWriter = nil
        captureQueue.sync {
            if session.isRunning {
                session.stopRunning()
            }
        }
        audioQueue.sync {}
        unfinishedWriter?.cancelAndCleanup()
    }

    public func selectMicrophone(_ microphoneID: String) {
        guard !isRecording else { return }
        selectedMicrophoneID = microphoneID
        configureAudioInput(for: microphoneID)
    }

    public func startRecording() {
        guard !isRecording else { return }
        guard discoveryService.authorizationState == .authorized else {
            errorMessage = "Grant camera access before recording."
            return
        }
        guard selectedCameraID != nil else {
            errorMessage = "No active camera selected."
            return
        }

        let minimumFreeBytes: Int64 = (settings.resolution == .p4K) ? 300 * 1024 * 1024 : 100 * 1024 * 1024
        if let availableBytes = (try? FileManager.default.temporaryDirectory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]))?.volumeAvailableCapacityForImportantUsage,
           availableBytes < minimumFreeBytes {
            let neededMB = minimumFreeBytes / (1024 * 1024)
            errorMessage = "Low disk space: free at least \(neededMB) MB before starting a \(settings.resolution.rawValue) recording."
            return
        }

        errorMessage = nil
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(Self.tempFilePrefix)\(UUID().uuidString).mp4")

        let shouldIncludeAudio = (
            microphoneDiscoveryService.authorizationState == .authorized
            && selectedMicrophoneID != nil
            && !audioSettings.isMuted
        )

        do {
            let writer = try VerticalMP4WriterEngine(
                outputURL: tempURL,
                videoSettings: settings,
                audioSettings: shouldIncludeAudio ? audioSettings : nil,
                includeAudio: shouldIncludeAudio
            )
            activeWriter = writer
            sampleDelegate.activeWriter = writer

            isRecording = true
            isPaused = false
            elapsedSeconds = 0
            accumulatedActiveSeconds = 0
            currentSegmentStartDate = Date()

            let audioLabel = shouldIncludeAudio ? "48 kHz \(audioSettings.channelMode.rawValue) AAC" : "Video Only (Muted)"
            statusMessage = "Recording \(settings.resolution.rawValue) • \(settings.frameRate.displayLabel) • \(settings.codec.rawValue) • \(audioLabel)"

            recordingTimer?.invalidate()
            recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.isRecording else { return }
                    if self.activeWriter?.currentFailure != nil {
                        // Disk full, encoder failure or lost volume: stop now instead of "recording" nothing.
                        await self.stopRecordingAndSave()
                        return
                    }
                    guard !self.isPaused, let start = self.currentSegmentStartDate else { return }
                    self.elapsedSeconds = self.accumulatedActiveSeconds + Date().timeIntervalSince(start)
                }
            }
        } catch {
            errorMessage = "Could not start MP4 recording: \(error.localizedDescription)"
        }
    }

    public func togglePauseRecording() {
        guard isRecording, let writer = activeWriter else { return }
        if isPaused {
            // Resume
            isPaused = false
            currentSegmentStartDate = Date()
            writer.setPaused(false)
            statusMessage = "Recording resumed (\(settings.resolution.rawValue) • \(settings.frameRate.displayLabel))."
        } else {
            // Pause
            if let start = currentSegmentStartDate {
                accumulatedActiveSeconds += Date().timeIntervalSince(start)
                elapsedSeconds = accumulatedActiveSeconds
            }
            currentSegmentStartDate = nil
            isPaused = true
            writer.setPaused(true)
            statusMessage = "Recording paused."
        }
    }

    public func stopRecordingAndSave() async {
        guard isRecording else { return }

        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false
        isPaused = false
        currentSegmentStartDate = nil

        let finishedWriter = activeWriter
        activeWriter = nil
        sampleDelegate.activeWriter = nil
        captureQueue.sync {}
        audioQueue.sync {}

        guard let writer = finishedWriter else { return }
        statusMessage = "Saving Fast Start MP4 to \(saveDestinationManager.displayFolderName)…"

        let result = await writer.finish()
        switch result {
        case .success(let tempURL):
            do {
                let destinationURL = try saveDestinationManager.saveFinalizedFile(
                    from: tempURL,
                    fileName: Self.defaultFileName()
                )
                lastSavedVideoURL = destinationURL
                let folderName = destinationURL.deletingLastPathComponent().lastPathComponent
                statusMessage = "Saved \(destinationURL.lastPathComponent) in \(folderName)"
                errorMessage = nil
            } catch {
                // Never delete a finished take because the destination was unavailable: keep it and
                // let the user recover it (it is removed automatically only after 24 hours).
                lastSavedVideoURL = tempURL
                errorMessage = "Could not save MP4: \(error.localizedDescription) The finished recording was kept — use Reveal Last Video in Finder to recover it."
                statusMessage = "Save failed. Recording kept in temporary storage."
            }
        case .failure(let error):
            try? FileManager.default.removeItem(at: writer.tempOutputURL)
            errorMessage = "Recording failed: \(error.localizedDescription)"
            statusMessage = "Recording stopped."
        }

        applyPreferredCameraIfAvailable(forceConfigure: false)
        applyPreferredMicrophoneIfAvailable(forceConfigure: false)
    }

    public func openSystemCameraPrivacySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") {
            NSWorkspace.shared.open(url)
        }
    }

    private func configureVideoInput(for cameraID: String) {
        let targetFPS = settings.frameRate.rawValue
        let desiredShortSide = settings.resolution.height
        let session = self.session
        let videoOutput = self.videoOutput
        let sampleDelegate = self.sampleDelegate
        let captureQueue = self.captureQueue

        captureQueue.async { [weak self] in
            guard let device = AVCaptureDevice(uniqueID: cameraID), device.isConnected, !device.isSuspended else {
                Task { @MainActor [weak self] in
                    self?.errorMessage = "Selected camera is unavailable."
                }
                return
            }

            session.beginConfiguration()
            session.sessionPreset = .high

            for existingInput in session.inputs {
                if let deviceInput = existingInput as? AVCaptureDeviceInput,
                   deviceInput.device.hasMediaType(.video) {
                    session.removeInput(existingInput)
                }
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if session.canAddInput(input) {
                    session.addInput(input)
                }

                Self.applyFormatAndFrameRate(
                    targetFPS: targetFPS,
                    desiredSourceHeight: desiredShortSide,
                    to: device
                )

                if !session.outputs.contains(videoOutput) {
                    videoOutput.alwaysDiscardsLateVideoFrames = true
                    videoOutput.videoSettings = [
                        kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
                    ]
                    videoOutput.setSampleBufferDelegate(sampleDelegate, queue: captureQueue)
                    if session.canAddOutput(videoOutput) {
                        session.addOutput(videoOutput)
                    }
                }

                session.commitConfiguration()
                if !session.isRunning {
                    session.startRunning()
                }

                let deviceName = device.localizedName
                Task { @MainActor [weak self] in
                    self?.errorMessage = nil
                    self?.statusMessage = "Live preview: \(deviceName)"
                    self?.observeReactions(for: cameraID)
                }
            } catch {
                session.commitConfiguration()
                Task { @MainActor [weak self] in
                    self?.errorMessage = "Camera setup failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func configureAudioInput(for microphoneID: String) {
        let session = self.session
        let audioOutput = self.audioOutput
        let sampleDelegate = self.sampleDelegate
        let audioQueue = self.audioQueue

        captureQueue.async { [weak self] in
            guard let device = AVCaptureDevice(uniqueID: microphoneID), device.isConnected, !device.isSuspended else {
                Task { @MainActor [weak self] in
                    self?.errorMessage = "Selected microphone is unavailable."
                }
                return
            }

            session.beginConfiguration()
            for existingInput in session.inputs {
                if let deviceInput = existingInput as? AVCaptureDeviceInput,
                   deviceInput.device.hasMediaType(.audio) {
                    session.removeInput(existingInput)
                }
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if session.canAddInput(input) {
                    session.addInput(input)
                }

                if !session.outputs.contains(audioOutput) {
                    audioOutput.setSampleBufferDelegate(sampleDelegate, queue: audioQueue)
                    if session.canAddOutput(audioOutput) {
                        session.addOutput(audioOutput)
                    }
                }

                session.commitConfiguration()
                if !session.isRunning {
                    session.startRunning()
                }

                Task { @MainActor [weak self] in
                    self?.refreshMicMode()
                }
            } catch {
                session.commitConfiguration()
                Task { @MainActor [weak self] in
                    self?.errorMessage = "Microphone setup failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private static func defaultFileName() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "Stelrim-Short-\(formatter.string(from: Date())).mp4"
    }
}

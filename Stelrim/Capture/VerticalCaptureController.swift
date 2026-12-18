import AppKit
import AVFoundation
import Combine
import CoreImage
import Foundation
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
    let tempOutputURL: URL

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
                guard assetWriter.startWriting() else { return }
                assetWriter.startSession(atSourceTime: adjustedPTS)
                sessionStartTime = adjustedPTS
                hasStartedSession = true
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

            ciContext.render(
                scaled,
                to: destinationBuffer,
                bounds: CGRect(origin: .zero, size: targetSize),
                colorSpace: CGColorSpaceCreateDeviceRGB()
            )

            _ = pixelBufferAdaptor.append(destinationBuffer, withPresentationTime: adjustedPTS)
        }
    }

    func appendAudio(sampleBuffer: CMSampleBuffer) {
        writerQueue.sync {
            guard !isFinishing,
                  !isPaused,
                  !pauseStartTime.isValid,
                  hasStartedSession,
                  let audioInput,
                  audioInput.isReadyForMoreMediaData else {
                return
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

            _ = audioInput.append(bufferToAppend)
        }
    }

    func finish() async -> Result<URL, Error> {
        let started: Bool = writerQueue.sync {
            isFinishing = true
            return hasStartedSession
        }

        guard started else {
            assetWriter.cancelWriting()
            return .failure(NSError(
                domain: "com.crispvanelabs.stelrim.capture",
                code: 1002,
                userInfo: [NSLocalizedDescriptionKey: "No video frames were captured."]
            ))
        }

        videoInput.markAsFinished()
        audioInput?.markAsFinished()

        return await withCheckedContinuation { continuation in
            assetWriter.finishWriting { [weak self] in
                guard let self else { return }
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
    var activeWriter: VerticalMP4WriterEngine?
    var isAudioMuted: Bool = false
    var onAudioLevelUpdate: (@Sendable (Double) -> Void)?
    private var lastMeterUpdate: CFAbsoluteTime = 0

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        if output is AVCaptureVideoDataOutput {
            activeWriter?.appendVideo(sampleBuffer: sampleBuffer)
        } else if output is AVCaptureAudioDataOutput {
            let now = CFAbsoluteTimeGetCurrent()
            if now - lastMeterUpdate >= 0.06 {
                lastMeterUpdate = now
                let level = isAudioMuted ? 0.0 : AudioLevelCalculator.normalizedLevel(from: sampleBuffer)
                onAudioLevelUpdate?(level)
            }

            if !isAudioMuted {
                activeWriter?.appendAudio(sampleBuffer: sampleBuffer)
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
            audioQueue.async { [sampleDelegate] in
                sampleDelegate.isAudioMuted = muted
            }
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
        captureQueue.async {
            guard let device = AVCaptureDevice(uniqueID: cameraID) else { return }
            try? device.lockForConfiguration()
            let desiredDuration = CMTime(value: 1, timescale: CMTimeScale(targetFPS))
            let supportsRate = device.activeFormat.videoSupportedFrameRateRanges.contains { range in
                Double(targetFPS) >= range.minFrameRate && Double(targetFPS) <= range.maxFrameRate
            }
            if supportsRate {
                device.activeVideoMinFrameDuration = desiredDuration
                device.activeVideoMaxFrameDuration = desiredDuration
            }
            device.unlockForConfiguration()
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
        captureQueue.sync {
            self.sampleDelegate.activeWriter = nil
            if session.isRunning {
                session.stopRunning()
            }
        }
        if let unfinishedWriter {
            try? FileManager.default.removeItem(at: unfinishedWriter.tempOutputURL)
        }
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

        errorMessage = nil
        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("stelrim-temp-\(UUID().uuidString).mp4")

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
            captureQueue.sync {
                self.sampleDelegate.activeWriter = writer
            }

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
                    guard let self, self.isRecording, !self.isPaused, let start = self.currentSegmentStartDate else { return }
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
        captureQueue.sync {
            self.sampleDelegate.activeWriter = nil
        }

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
                statusMessage = "Saved \(destinationURL.lastPathComponent) in \(saveDestinationManager.displayFolderName)"
                errorMessage = nil
            } catch {
                try? FileManager.default.removeItem(at: tempURL)
                errorMessage = "Could not save MP4: \(error.localizedDescription)"
                statusMessage = "Save failed."
            }
        case .failure(let error):
            try? FileManager.default.removeItem(at: writer.tempOutputURL)
            errorMessage = error.localizedDescription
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

                try? device.lockForConfiguration()
                let desiredDuration = CMTime(value: 1, timescale: CMTimeScale(targetFPS))
                let supportsRate = device.activeFormat.videoSupportedFrameRateRanges.contains { range in
                    Double(targetFPS) >= range.minFrameRate && Double(targetFPS) <= range.maxFrameRate
                }
                if supportsRate {
                    device.activeVideoMinFrameDuration = desiredDuration
                    device.activeVideoMaxFrameDuration = desiredDuration
                }
                device.unlockForConfiguration()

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

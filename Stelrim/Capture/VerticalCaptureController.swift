import AppKit
import AVFoundation
import CoreImage
import Foundation
import UniformTypeIdentifiers

/// Thread-safe video + 48 kHz AAC audio writer executing strictly on a dedicated serial queue.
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
        // Enable Fast Start (moov atom moved to front for instant YouTube Shorts mobile playback).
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

    func appendVideo(sampleBuffer: CMSampleBuffer) {
        writerQueue.sync {
            guard !isFinishing else { return }
            guard let sourcePixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

            if !hasStartedSession {
                guard assetWriter.startWriting() else { return }
                assetWriter.startSession(atSourceTime: presentationTime)
                sessionStartTime = presentationTime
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

            _ = pixelBufferAdaptor.append(destinationBuffer, withPresentationTime: presentationTime)
        }
    }

    func appendAudio(sampleBuffer: CMSampleBuffer) {
        writerQueue.sync {
            guard !isFinishing,
                  hasStartedSession,
                  let audioInput,
                  audioInput.isReadyForMoreMediaData else {
                return
            }

            let pts = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)
            guard pts.isValid, sessionStartTime.isValid, CMTimeCompare(pts, sessionStartTime) >= 0 else {
                return
            }

            _ = audioInput.append(sampleBuffer)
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
    public let session = AVCaptureSession()
    public let discoveryService = CameraDiscoveryService()
    public let microphoneDiscoveryService = MicrophoneDiscoveryService()

    @Published public var selectedCameraID: String?
    @Published public var selectedMicrophoneID: String?
    @Published public var settings: VideoRecordingSettings = .default
    @Published public var audioSettings: AudioCaptureSettings = .default {
        didSet {
            let muted = audioSettings.isMuted
            audioQueue.async { [sampleDelegate] in
                sampleDelegate.isAudioMuted = muted
            }
            if muted {
                liveAudioLevel = 0.0
            }
        }
    }
    @Published public var showSafeZoneGuides: Bool = true
    @Published public private(set) var liveAudioLevel: Double = 0.0
    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var elapsedSeconds: TimeInterval = 0
    @Published public private(set) var statusMessage: String = "Select a camera to begin."
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var lastSavedVideoURL: URL?

    private let captureQueue = DispatchQueue(label: "com.crispvanelabs.stelrim.captureQueue", qos: .userInitiated)
    private let audioQueue = DispatchQueue(label: "com.crispvanelabs.stelrim.audioQueue", qos: .userInitiated)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let audioOutput = AVCaptureAudioDataOutput()
    private let sampleDelegate = CaptureSampleBufferDelegate()
    private var activeWriter: VerticalMP4WriterEngine?
    private var recordingTimer: Timer?
    private var recordingStartDate: Date?

    public init() {
        sampleDelegate.onAudioLevelUpdate = { [weak self] level in
            Task { @MainActor [weak self] in
                self?.liveAudioLevel = level
            }
        }
    }

    public func bootstrapCameraSession() async {
        errorMessage = nil
        let cameraAuthorized = await discoveryService.requestAccessIfNeeded()
        let micAuthorized = await microphoneDiscoveryService.requestAccessIfNeeded()

        if !cameraAuthorized {
            statusMessage = "Camera access is required for live 9:16 preview."
            errorMessage = "Camera permission denied. Enable Stelrim under System Settings > Privacy & Security > Camera."
        } else {
            if selectedCameraID == nil, let firstCam = discoveryService.cameras.first {
                selectedCameraID = firstCam.id
            }
            if let cameraID = selectedCameraID {
                configureVideoInput(for: cameraID)
            } else {
                statusMessage = "No camera detected. Connect a webcam or iPhone Continuity Camera."
            }
        }

        if micAuthorized {
            if selectedMicrophoneID == nil, let firstMic = microphoneDiscoveryService.microphones.first {
                selectedMicrophoneID = firstMic.id
            }
            if let micID = selectedMicrophoneID {
                configureAudioInput(for: micID)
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
            elapsedSeconds = 0
            recordingStartDate = Date()
            let audioLabel = shouldIncludeAudio ? "48 kHz \(audioSettings.channelMode.rawValue) AAC" : "Video Only (Muted)"
            statusMessage = "Recording \(settings.resolution.rawValue) • \(settings.frameRate.displayLabel) • \(settings.codec.rawValue) • \(audioLabel)"

            recordingTimer?.invalidate()
            recordingTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
                Task { @MainActor in
                    guard let self, let start = self.recordingStartDate else { return }
                    self.elapsedSeconds = Date().timeIntervalSince(start)
                }
            }
        } catch {
            errorMessage = "Could not start MP4 recording: \(error.localizedDescription)"
        }
    }

    public func stopRecordingAndPromptSave() async {
        guard isRecording else { return }

        recordingTimer?.invalidate()
        recordingTimer = nil
        isRecording = false

        let finishedWriter = activeWriter
        activeWriter = nil
        captureQueue.sync {
            self.sampleDelegate.activeWriter = nil
        }

        guard let writer = finishedWriter else { return }
        statusMessage = "Finalizing Fast Start MP4…"

        let result = await writer.finish()
        switch result {
        case .success(let tempURL):
            presentSavePanel(for: tempURL)
        case .failure(let error):
            try? FileManager.default.removeItem(at: writer.tempOutputURL)
            errorMessage = error.localizedDescription
            statusMessage = "Recording stopped."
        }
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

        captureQueue.async {
            guard let device = AVCaptureDevice(uniqueID: cameraID) else {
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

        captureQueue.async {
            guard let device = AVCaptureDevice(uniqueID: microphoneID) else {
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
            } catch {
                session.commitConfiguration()
                Task { @MainActor [weak self] in
                    self?.errorMessage = "Microphone setup failed: \(error.localizedDescription)"
                }
            }
        }
    }

    private func presentSavePanel(for tempURL: URL) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.canCreateDirectories = true
        panel.nameFieldStringValue = Self.defaultFileName()
        panel.title = "Save YouTube Short (.mp4)"

        let response = panel.runModal()
        if response == .OK, let destinationURL = panel.url {
            do {
                if FileManager.default.fileExists(atPath: destinationURL.path) {
                    try FileManager.default.removeItem(at: destinationURL)
                }
                try FileManager.default.moveItem(at: tempURL, to: destinationURL)
                lastSavedVideoURL = destinationURL
                statusMessage = "Saved \(destinationURL.lastPathComponent)"
                errorMessage = nil
            } catch {
                try? FileManager.default.removeItem(at: tempURL)
                errorMessage = "Could not save MP4: \(error.localizedDescription)"
                statusMessage = "Save failed."
            }
        } else {
            try? FileManager.default.removeItem(at: tempURL)
            statusMessage = "Recording discarded (Save cancelled)."
        }
    }

    private static func defaultFileName() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        return "Stelrim-Short-\(formatter.string(from: Date())).mp4"
    }
}

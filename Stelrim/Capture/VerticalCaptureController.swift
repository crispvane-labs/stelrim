import AppKit
import AVFoundation
import CoreImage
import Foundation
import UniformTypeIdentifiers

/// Thread-safe video writer executing strictly on the dedicated capture serial queue.
private final class VerticalMP4WriterEngine: @unchecked Sendable {
    private let assetWriter: AVAssetWriter
    private let videoInput: AVAssetWriterInput
    private let pixelBufferAdaptor: AVAssetWriterInputPixelBufferAdaptor
    private let ciContext: CIContext
    private let targetSize: CGSize
    private var hasStartedSession = false
    let tempOutputURL: URL

    init(outputURL: URL, settings: VideoRecordingSettings) throws {
        self.tempOutputURL = outputURL
        self.targetSize = settings.resolution.dimensions
        self.ciContext = CIContext(options: [.useSoftwareRenderer: false])

        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        // Enable Fast Start (moov atom moved to front for instant YouTube Shorts mobile playback).
        writer.shouldOptimizeForNetworkUse = true

        let input = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: settings.makeAVVideoOutputSettings()
        )
        input.expectsMediaDataInRealTime = true

        let sourcePixelBufferAttributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: settings.resolution.width,
            kCVPixelBufferHeightKey as String: settings.resolution.height,
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: sourcePixelBufferAttributes
        )

        guard writer.canAdd(input) else {
            throw NSError(
                domain: "com.crispvanelabs.stelrim.capture",
                code: 1001,
                userInfo: [NSLocalizedDescriptionKey: "Unable to attach video input to MP4 writer."]
            )
        }
        writer.add(input)

        self.assetWriter = writer
        self.videoInput = input
        self.pixelBufferAdaptor = adaptor
    }

    func append(sampleBuffer: CMSampleBuffer) {
        guard let sourcePixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let presentationTime = CMSampleBufferGetPresentationTimeStamp(sampleBuffer)

        if !hasStartedSession {
            guard assetWriter.startWriting() else { return }
            assetWriter.startSession(atSourceTime: presentationTime)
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

    func finish() async -> Result<URL, Error> {
        guard hasStartedSession else {
            assetWriter.cancelWriting()
            return .failure(NSError(
                domain: "com.crispvanelabs.stelrim.capture",
                code: 1002,
                userInfo: [NSLocalizedDescriptionKey: "No video frames were captured."]
            ))
        }

        videoInput.markAsFinished()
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

private final class CaptureSampleBufferDelegate: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate, @unchecked Sendable {
    var activeWriter: VerticalMP4WriterEngine?

    func captureOutput(
        _ output: AVCaptureOutput,
        didOutput sampleBuffer: CMSampleBuffer,
        from connection: AVCaptureConnection
    ) {
        activeWriter?.append(sampleBuffer: sampleBuffer)
    }
}

@MainActor
public final class VerticalCaptureController: ObservableObject {
    public let session = AVCaptureSession()
    public let discoveryService = CameraDiscoveryService()

    @Published public var selectedCameraID: String?
    @Published public var settings: VideoRecordingSettings = .default
    @Published public var showSafeZoneGuides: Bool = true
    @Published public private(set) var isRecording: Bool = false
    @Published public private(set) var elapsedSeconds: TimeInterval = 0
    @Published public private(set) var statusMessage: String = "Select a camera to begin."
    @Published public private(set) var errorMessage: String?

    private let captureQueue = DispatchQueue(label: "com.crispvanelabs.stelrim.captureQueue", qos: .userInitiated)
    private let videoOutput = AVCaptureVideoDataOutput()
    private let sampleDelegate = CaptureSampleBufferDelegate()
    private var activeWriter: VerticalMP4WriterEngine?
    private var recordingTimer: Timer?
    private var recordingStartDate: Date?

    public init() {}

    public func bootstrapCameraSession() async {
        errorMessage = nil
        let authorized = await discoveryService.requestAccessIfNeeded()
        guard authorized else {
            statusMessage = "Camera access is required for live 9:16 preview."
            errorMessage = "Camera permission denied. Enable Stelrim under System Settings > Privacy & Security > Camera."
            return
        }

        if selectedCameraID == nil, let first = discoveryService.cameras.first {
            selectedCameraID = first.id
        }

        if let cameraID = selectedCameraID {
            configureSession(for: cameraID)
        } else {
            statusMessage = "No camera detected. Connect a webcam or iPhone Continuity Camera."
        }
    }

    public func selectCamera(_ cameraID: String) {
        guard !isRecording else { return }
        selectedCameraID = cameraID
        configureSession(for: cameraID)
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

        do {
            let writer = try VerticalMP4WriterEngine(outputURL: tempURL, settings: settings)
            activeWriter = writer
            captureQueue.sync {
                self.sampleDelegate.activeWriter = writer
            }

            isRecording = true
            elapsedSeconds = 0
            recordingStartDate = Date()
            statusMessage = "Recording \(settings.resolution.rawValue) • \(settings.frameRate.displayLabel) • \(settings.codec.rawValue)"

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

    private func configureSession(for cameraID: String) {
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
                session.removeInput(existingInput)
            }

            do {
                let input = try AVCaptureDeviceInput(device: device)
                if session.canAddInput(input) {
                    session.addInput(input)
                }

                // Attempt to match requested 30/60 fps when supported by hardware.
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

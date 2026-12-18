import AVFoundation
import CoreGraphics
import Foundation
import VideoToolbox

public enum VideoResolutionPreset: String, CaseIterable, Identifiable, Sendable {
    case p720 = "720p"
    case p1080 = "1080p"
    case p4K = "4K"

    public var id: String { rawValue }

    /// Strict 9:16 vertical dimensions (width × height) with zero black-bar padding.
    public var dimensions: CGSize {
        switch self {
        case .p720:
            return CGSize(width: 720, height: 1280)
        case .p1080:
            return CGSize(width: 1080, height: 1920)
        case .p4K:
            return CGSize(width: 2160, height: 3840)
        }
    }

    public var width: Int { Int(dimensions.width) }
    public var height: Int { Int(dimensions.height) }

    public var displayLabel: String {
        switch self {
        case .p720:
            return "720p (720 × 1280 • Low Bandwidth)"
        case .p1080:
            return "1080p (1080 × 1920 • Recommended)"
        case .p4K:
            return "4K UHD (2160 × 3840 • High End)"
        }
    }
}

public enum VideoFrameRate: Int, CaseIterable, Identifiable, Sendable {
    case fps30 = 30
    case fps60 = 60

    public var id: Int { rawValue }

    public var displayLabel: String {
        "\(rawValue) fps"
    }
}

public enum VideoCodecOption: String, CaseIterable, Identifiable, Sendable {
    case h264 = "H.264"
    case hevc = "HEVC"

    public var id: String { rawValue }

    public var avCodecType: AVVideoCodecType {
        switch self {
        case .h264:
            return .h264
        case .hevc:
            return .hevc
        }
    }

    public var displayLabel: String {
        switch self {
        case .h264:
            return "H.264 (Universal / Low-End Friendly)"
        case .hevc:
            return "HEVC (Smaller 4K Files / Apple Silicon)"
        }
    }
}

public struct VideoRecordingSettings: Equatable, Sendable {
    public var resolution: VideoResolutionPreset
    public var frameRate: VideoFrameRate
    public var codec: VideoCodecOption

    public static let `default` = VideoRecordingSettings(
        resolution: .p1080,
        frameRate: .fps30,
        codec: .h264
    )

    public init(
        resolution: VideoResolutionPreset = .p1080,
        frameRate: VideoFrameRate = .fps30,
        codec: VideoCodecOption = .h264
    ) {
        self.resolution = resolution
        self.frameRate = frameRate
        self.codec = codec
    }

    /// Recommended VBR target bitrates aligned with YouTube Shorts 9:16 ingest guidelines.
    public var targetBitrateBps: Int {
        switch (resolution, frameRate, codec) {
        case (.p720, .fps30, .h264): return 4_500_000
        case (.p720, .fps30, .hevc): return 3_000_000
        case (.p720, .fps60, .h264): return 6_500_000
        case (.p720, .fps60, .hevc): return 4_500_000
        case (.p1080, .fps30, .h264): return 10_000_000
        case (.p1080, .fps30, .hevc): return 6_500_000
        case (.p1080, .fps60, .h264): return 14_000_000
        case (.p1080, .fps60, .hevc): return 9_500_000
        case (.p4K, .fps30, .h264): return 40_000_000
        case (.p4K, .fps30, .hevc): return 28_000_000
        case (.p4K, .fps60, .h264): return 60_000_000
        case (.p4K, .fps60, .hevc): return 45_000_000
        }
    }

    /// Generates AVAssetWriter video output settings using hardware VideoToolbox acceleration.
    public func makeAVVideoOutputSettings() -> [String: Any] {
        var compression: [String: Any] = [
            AVVideoAverageBitRateKey: targetBitrateBps,
            AVVideoExpectedSourceFrameRateKey: frameRate.rawValue,
            AVVideoMaxKeyFrameIntervalKey: frameRate.rawValue * 2
        ]

        switch codec {
        case .h264:
            compression[AVVideoProfileLevelKey] = AVVideoProfileLevelH264HighAutoLevel
            compression[AVVideoH264EntropyModeKey] = AVVideoH264EntropyModeCABAC
        case .hevc:
            compression[AVVideoProfileLevelKey] = kVTProfileLevel_HEVC_Main_AutoLevel as String
        }

        let colorProperties: [String: Any] = [
            AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
            AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
            AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2
        ]

        return [
            AVVideoCodecKey: codec.avCodecType,
            AVVideoWidthKey: resolution.width,
            AVVideoHeightKey: resolution.height,
            AVVideoColorPropertiesKey: colorProperties,
            AVVideoCompressionPropertiesKey: compression
        ]
    }
}

public enum VerticalCropCalculator {
    public static let targetAspectRatio: CGFloat = 9.0 / 16.0

    /// Computes a centered 9:16 crop rectangle inside any source frame size (landscape or portrait).
    public static func centerCropRect(for sourceSize: CGSize) -> CGRect {
        guard sourceSize.width > 0, sourceSize.height > 0 else {
            return .zero
        }

        let sourceAspect = sourceSize.width / sourceSize.height
        if abs(sourceAspect - targetAspectRatio) < 0.0001 {
            return CGRect(origin: .zero, size: sourceSize)
        }

        if sourceAspect > targetAspectRatio {
            // Source is wider than 9:16 (typical MacBook / webcam landscape feed) -> crop left & right.
            let cropWidth = (sourceSize.height * targetAspectRatio).rounded(.toNearestOrAwayFromZero)
            let clampedWidth = min(cropWidth, sourceSize.width)
            let originX = ((sourceSize.width - clampedWidth) / 2.0).rounded(.toNearestOrAwayFromZero)
            return CGRect(x: originX, y: 0, width: clampedWidth, height: sourceSize.height)
        } else {
            // Source is taller/narrower than 9:16 -> crop top & bottom.
            let cropHeight = (sourceSize.width / targetAspectRatio).rounded(.toNearestOrAwayFromZero)
            let clampedHeight = min(cropHeight, sourceSize.height)
            let originY = ((sourceSize.height - clampedHeight) / 2.0).rounded(.toNearestOrAwayFromZero)
            return CGRect(x: 0, y: originY, width: sourceSize.width, height: clampedHeight)
        }
    }
}

public enum ShortsDurationStatus: Equatable, Sendable {
    case standardShort
    case extendedShort
    case exceedsShortsLimit

    public static let standardLimitSeconds: TimeInterval = 60
    public static let maximumShortsSeconds: TimeInterval = 180

    public static func evaluate(seconds: TimeInterval) -> ShortsDurationStatus {
        if seconds > maximumShortsSeconds {
            return .exceedsShortsLimit
        } else if seconds > standardLimitSeconds {
            return .extendedShort
        } else {
            return .standardShort
        }
    }

    public var statusLabel: String {
        switch self {
        case .standardShort:
            return "YouTube Short (≤ 60s)"
        case .extendedShort:
            return "Extended YouTube Short (≤ 3:00)"
        case .exceedsShortsLimit:
            return "Exceeds 3:00 Shorts Limit"
        }
    }
}

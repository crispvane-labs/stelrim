import AVFoundation
import Foundation

public enum AudioChannelMode: String, CaseIterable, Identifiable, Sendable {
    case stereo = "Stereo"
    case mono = "Mono"

    public var id: String { rawValue }

    public var channelCount: Int {
        switch self {
        case .stereo: return 2
        case .mono: return 1
        }
    }

    public var targetBitrateBps: Int {
        switch self {
        case .stereo: return 192_000
        case .mono: return 128_000
        }
    }

    public var displayLabel: String {
        switch self {
        case .stereo: return "Stereo (192 kbps)"
        case .mono: return "Mono (128 kbps)"
        }
    }
}

public struct AudioCaptureSettings: Equatable, Sendable {
    public static let standardSampleRateHz: Double = 48_000

    public var channelMode: AudioChannelMode
    public var isMuted: Bool

    public static let `default` = AudioCaptureSettings(
        channelMode: .stereo,
        isMuted: false
    )

    public init(channelMode: AudioChannelMode = .stereo, isMuted: Bool = false) {
        self.channelMode = channelMode
        self.isMuted = isMuted
    }

    /// Generates YouTube Shorts–compliant 48 kHz AAC-LC output settings for AVAssetWriterInput.
    public func makeAVAudioOutputSettings() -> [String: Any] {
        [
            AVFormatIDKey: kAudioFormatMPEG4AAC,
            AVSampleRateKey: Self.standardSampleRateHz,
            AVNumberOfChannelsKey: channelMode.channelCount,
            AVEncoderBitRateKey: channelMode.targetBitrateBps
        ]
    }
}

public enum AudioLevelCalculator {
    /// Computes a normalized 0.0...1.0 meter level from Float32 PCM samples using a -60 dB noise floor.
    public static func normalizedLevel(fromFloatSamples samples: [Float]) -> Double {
        guard !samples.isEmpty else { return 0.0 }

        var sumSquares: Double = 0.0
        var validCount = 0
        for sample in samples where sample.isFinite {
            let clamped = max(-1.0, min(1.0, Double(sample)))
            sumSquares += clamped * clamped
            validCount += 1
        }
        guard validCount > 0 else { return 0.0 }

        let rms = sqrt(sumSquares / Double(validCount))
        guard rms > 0.00001 else { return 0.0 }

        let decibels = 20.0 * log10(rms)
        let minDb = -60.0
        let normalized = (decibels - minDb) / abs(minDb)
        return max(0.0, min(1.0, normalized))
    }

    /// Extracts normalized 0.0...1.0 VU meter level from an incoming CoreMedia audio sample buffer.
    public static func normalizedLevel(from sampleBuffer: CMSampleBuffer) -> Double {
        guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer),
              let formatDesc = CMSampleBufferGetFormatDescription(sampleBuffer),
              let asbdPtr = CMAudioFormatDescriptionGetStreamBasicDescription(formatDesc) else {
            return 0.0
        }

        let asbd = asbdPtr.pointee
        var lengthAtOffset = 0
        var totalLength = 0
        var dataPointer: UnsafeMutablePointer<Int8>?

        let status = CMBlockBufferGetDataPointer(
            blockBuffer,
            atOffset: 0,
            lengthAtOffsetOut: &lengthAtOffset,
            totalLengthOut: &totalLength,
            dataPointerOut: &dataPointer
        )
        // Only `lengthAtOffset` bytes are guaranteed contiguous at `dataPointer`; a non-contiguous block
        // buffer has `totalLength > lengthAtOffset`, and reading up to `totalLength` would run off the end.
        let readableLength = min(lengthAtOffset, totalLength)
        guard status == kCMBlockBufferNoErr, let rawPtr = dataPointer, readableLength > 0 else {
            return 0.0
        }

        let isFloat = (asbd.mFormatFlags & kAudioFormatFlagIsFloat) != 0
        if isFloat && asbd.mBitsPerChannel == 32 {
            let count = readableLength / MemoryLayout<Float>.size
            let floatPtr = UnsafeRawPointer(rawPtr).bindMemory(to: Float.self, capacity: count)
            let buffer = Array(UnsafeBufferPointer(start: floatPtr, count: min(count, 2048)))
            return normalizedLevel(fromFloatSamples: buffer)
        } else if asbd.mBitsPerChannel == 16 {
            let count = readableLength / MemoryLayout<Int16>.size
            let int16Ptr = UnsafeRawPointer(rawPtr).bindMemory(to: Int16.self, capacity: count)
            let sampleCount = min(count, 2048)
            var floats = [Float]()
            floats.reserveCapacity(sampleCount)
            for i in 0..<sampleCount {
                floats.append(Float(int16Ptr[i]) / Float(Int16.max))
            }
            return normalizedLevel(fromFloatSamples: floats)
        }

        return 0.0
    }
}

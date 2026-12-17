import AVFoundation
import XCTest
@testable import Stelrim

final class AudioCaptureSettingsTests: XCTestCase {
    func testDefaultAudioSettingsAre48kHzStereoAAC192kbps() {
        let settings = AudioCaptureSettings.default
        XCTAssertEqual(settings.channelMode, .stereo)
        XCTAssertFalse(settings.isMuted)

        let dict = settings.makeAVAudioOutputSettings()
        XCTAssertEqual(dict[AVFormatIDKey] as? AudioFormatID, kAudioFormatMPEG4AAC)
        XCTAssertEqual(dict[AVSampleRateKey] as? Double, 48_000)
        XCTAssertEqual(dict[AVNumberOfChannelsKey] as? Int, 2)
        XCTAssertEqual(dict[AVEncoderBitRateKey] as? Int, 192_000)
    }

    func testMonoAudioSettingsUse128kbpsAt48kHz() {
        let settings = AudioCaptureSettings(channelMode: .mono, isMuted: false)
        let dict = settings.makeAVAudioOutputSettings()
        XCTAssertEqual(dict[AVFormatIDKey] as? AudioFormatID, kAudioFormatMPEG4AAC)
        XCTAssertEqual(dict[AVSampleRateKey] as? Double, 48_000)
        XCTAssertEqual(dict[AVNumberOfChannelsKey] as? Int, 1)
        XCTAssertEqual(dict[AVEncoderBitRateKey] as? Int, 128_000)
    }

    func testAudioLevelCalculatorHandlesSilenceFullScaleAndNonFiniteValues() {
        XCTAssertEqual(AudioLevelCalculator.normalizedLevel(fromFloatSamples: []), 0.0)
        XCTAssertEqual(AudioLevelCalculator.normalizedLevel(fromFloatSamples: [0, 0, 0, 0]), 0.0)
        XCTAssertEqual(AudioLevelCalculator.normalizedLevel(fromFloatSamples: [1.0, -1.0, 1.0, -1.0]), 1.0, accuracy: 0.001)
        XCTAssertEqual(AudioLevelCalculator.normalizedLevel(fromFloatSamples: [.nan, .infinity, -.infinity]), 0.0)

        let midLevel = AudioLevelCalculator.normalizedLevel(fromFloatSamples: [0.1, -0.1, 0.1, -0.1])
        XCTAssertGreaterThan(midLevel, 0.5)
        XCTAssertLessThan(midLevel, 0.8)
    }
}

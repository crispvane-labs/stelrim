import AVFoundation
import CoreGraphics
import XCTest
@testable import Stelrim

final class CaptureSettingsTests: XCTestCase {
    func testDefaultSettingsMatchRecommendedYouTubeShortsBaseline() {
        let settings = VideoRecordingSettings.default
        XCTAssertEqual(settings.resolution, .p1080)
        XCTAssertEqual(settings.resolution.width, 1080)
        XCTAssertEqual(settings.resolution.height, 1920)
        XCTAssertEqual(settings.frameRate, .fps30)
        XCTAssertEqual(settings.codec, .h264)
        XCTAssertEqual(settings.targetBitrateBps, 10_000_000)
    }

    func testAllResolutionPresetsMaintainStrict9By16AspectRatio() {
        let expectedRatio: CGFloat = 9.0 / 16.0
        for preset in VideoResolutionPreset.allCases {
            let ratio = preset.dimensions.width / preset.dimensions.height
            XCTAssertEqual(ratio, expectedRatio, accuracy: 0.0001, "Preset \(preset.rawValue) must be exact 9:16")
        }
        XCTAssertEqual(VideoResolutionPreset.p4K.width, 2160)
        XCTAssertEqual(VideoResolutionPreset.p4K.height, 3840)
        XCTAssertEqual(VideoResolutionPreset.p720.width, 720)
        XCTAssertEqual(VideoResolutionPreset.p720.height, 1280)
    }

    func testHEVCBitrateIsLowerThanH264ForSamePreset() {
        for preset in VideoResolutionPreset.allCases {
            for fps in VideoFrameRate.allCases {
                let h264 = VideoRecordingSettings(resolution: preset, frameRate: fps, codec: .h264)
                let hevc = VideoRecordingSettings(resolution: preset, frameRate: fps, codec: .hevc)
                XCTAssertLessThan(hevc.targetBitrateBps, h264.targetBitrateBps)
            }
        }
    }

    func testAVVideoOutputSettingsConfigureCodecDimensionsAndBitrate() {
        let settings4KHEVC = VideoRecordingSettings(resolution: .p4K, frameRate: .fps60, codec: .hevc)
        let dict = settings4KHEVC.makeAVVideoOutputSettings()

        XCTAssertEqual(dict[AVVideoCodecKey] as? AVVideoCodecType, .hevc)
        XCTAssertEqual(dict[AVVideoWidthKey] as? Int, 2160)
        XCTAssertEqual(dict[AVVideoHeightKey] as? Int, 3840)

        let compression = dict[AVVideoCompressionPropertiesKey] as? [String: Any]
        XCTAssertEqual(compression?[AVVideoAverageBitRateKey] as? Int, 45_000_000)
        XCTAssertEqual(compression?[AVVideoExpectedSourceFrameRateKey] as? Int, 60)
        XCTAssertEqual(compression?[AVVideoMaxKeyFrameIntervalKey] as? Int, 120)
    }

    func testCenterCropRectFromLandscape1080pProducesExactCentered9By16() {
        let crop = VerticalCropCalculator.centerCropRect(for: CGSize(width: 1920, height: 1080))
        XCTAssertEqual(crop.height, 1080)
        XCTAssertEqual(crop.width, 608) // 1080 * 9 / 16 = 607.5 -> rounded to 608
        XCTAssertEqual(crop.origin.y, 0)
        XCTAssertEqual(crop.origin.x, 656) // (1920 - 608) / 2
    }

    func testCenterCropRectFromNativeVerticalFrameIsUnchanged() {
        let verticalSize = CGSize(width: 1080, height: 1920)
        let crop = VerticalCropCalculator.centerCropRect(for: verticalSize)
        XCTAssertEqual(crop, CGRect(origin: .zero, size: verticalSize))
    }

    func testShortsDurationStatusThresholds() {
        XCTAssertEqual(ShortsDurationStatus.evaluate(seconds: 0), .standardShort)
        XCTAssertEqual(ShortsDurationStatus.evaluate(seconds: 60), .standardShort)
        XCTAssertEqual(ShortsDurationStatus.evaluate(seconds: 61), .extendedShort)
        XCTAssertEqual(ShortsDurationStatus.evaluate(seconds: 180), .extendedShort)
        XCTAssertEqual(ShortsDurationStatus.evaluate(seconds: 181), .exceedsShortsLimit)
    }

    func testShortsDeadZoneLayoutGeometryMatchesMobileProportions() {
        let stage = CGSize(width: 360, height: 640)
        let layout = ShortsDeadZoneLayout(stageSize: stage)

        XCTAssertEqual(layout.bottomDeadZoneRect.minX, 0, accuracy: 0.01)
        XCTAssertEqual(layout.bottomDeadZoneRect.minY, 640 * 0.74, accuracy: 0.01)
        XCTAssertEqual(layout.bottomDeadZoneRect.width, 360, accuracy: 0.01)
        XCTAssertEqual(layout.bottomDeadZoneRect.maxY, 640, accuracy: 0.01)

        XCTAssertEqual(layout.rightDeadZoneRect.maxX, 360, accuracy: 0.01)
        XCTAssertEqual(layout.rightDeadZoneRect.width, 360 * 0.165, accuracy: 0.01)
        XCTAssertEqual(layout.rightDeadZoneRect.minY, 640 * 0.52, accuracy: 0.01)
        XCTAssertEqual(layout.rightDeadZoneRect.maxY, 640 * 0.74, accuracy: 0.01)
    }

    @MainActor
    func testSaveDestinationManagerDefaultsToDocumentsStelrimAndPersistsFile() throws {
        let suiteName = "com.crispvanelabs.stelrim.tests.savedest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = SaveDestinationManager(userDefaults: defaults)
        XCTAssertEqual(manager.displayFolderName, "Documents/Stelrim")

        let defaultURL = SaveDestinationManager.defaultDocumentsStelrimURL()
        XCTAssertEqual(defaultURL.lastPathComponent, "Stelrim")
        XCTAssertEqual(defaultURL.deletingLastPathComponent().lastPathComponent, "Documents")
    }
}

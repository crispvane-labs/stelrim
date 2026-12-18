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

        let colorProps = dict[AVVideoColorPropertiesKey] as? [String: Any]
        XCTAssertEqual(colorProps?[AVVideoColorPrimariesKey] as? String, AVVideoColorPrimaries_ITU_R_709_2)
        XCTAssertEqual(colorProps?[AVVideoTransferFunctionKey] as? String, AVVideoTransferFunction_ITU_R_709_2)
        XCTAssertEqual(colorProps?[AVVideoYCbCrMatrixKey] as? String, AVVideoYCbCrMatrix_ITU_R_709_2)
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
        XCTAssertEqual(manager.displayFolderName, SaveDestinationManager.defaultDisplayName)
        XCTAssertTrue(manager.displayFolderName.hasSuffix("Documents/Stelrim"))

        let defaultURL = SaveDestinationManager.defaultDocumentsStelrimURL()
        XCTAssertEqual(defaultURL.lastPathComponent, "Stelrim")
        XCTAssertEqual(defaultURL.deletingLastPathComponent().lastPathComponent, "Documents")
    }

    @MainActor
    func testSaveNeverOverwritesExistingFileAndFallsBackWhenBookmarkIsUnusable() throws {
        let fileManager = FileManager.default
        let scratch = fileManager.temporaryDirectory
            .appendingPathComponent("stelrim-tests-\(UUID().uuidString)", isDirectory: true)
        try fileManager.createDirectory(at: scratch, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: scratch) }

        // Unique naming: an existing file is never replaced.
        let existing = scratch.appendingPathComponent("Clip.mp4")
        try Data("first".utf8).write(to: existing)
        let unique = SaveDestinationManager.uniqueDestinationURL(in: scratch, fileName: "Clip.mp4")
        XCTAssertEqual(unique.lastPathComponent, "Clip-2.mp4")
        XCTAssertEqual(try Data(contentsOf: existing), Data("first".utf8))

        // An unusable bookmark must not lose the recording: it falls back to the default folder.
        let suiteName = "com.crispvanelabs.stelrim.tests.savefallback.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }
        defaults.set(Data("not-a-bookmark".utf8), forKey: SaveDestinationManager.bookmarkStorageKey)
        defaults.set("Missing/Folder", forKey: SaveDestinationManager.displayNameStorageKey)

        let manager = SaveDestinationManager(userDefaults: defaults)
        let temp = scratch.appendingPathComponent("take.mp4")
        try Data("take".utf8).write(to: temp)
        let fileName = "Stelrim-Test-\(UUID().uuidString).mp4"

        let defaultDirectory = SaveDestinationManager.defaultDocumentsStelrimURL()
        let defaultDirectoryExisted = fileManager.fileExists(atPath: defaultDirectory.path)

        let saved = try manager.saveFinalizedFile(from: temp, fileName: fileName)
        defer {
            try? fileManager.removeItem(at: saved)
            if !defaultDirectoryExisted {
                // Leave no trace: remove the default folder only if this test created it.
                try? fileManager.removeItem(at: defaultDirectory)
            }
        }

        XCTAssertEqual(saved.deletingLastPathComponent().lastPathComponent, "Stelrim")
        XCTAssertEqual(try Data(contentsOf: saved), Data("take".utf8))
        XCTAssertFalse(fileManager.fileExists(atPath: temp.path))
        XCTAssertNotNil(manager.lastErrorMessage)
    }

    @MainActor
    func testSaveDestinationManagerRejectsPathLikeFileNames() throws {
        let suiteName = "com.crispvanelabs.stelrim.tests.pathcheck.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let manager = SaveDestinationManager(userDefaults: defaults)
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent("stelrim-path-test-\(UUID().uuidString).mp4")
        try Data("test".utf8).write(to: temporary)
        defer { try? FileManager.default.removeItem(at: temporary) }

        XCTAssertThrowsError(try manager.saveFinalizedFile(from: temporary, fileName: "../escape.mp4"))
        XCTAssertThrowsError(try manager.saveFinalizedFile(from: temporary, fileName: "sub/clip.mp4"))
        XCTAssertThrowsError(try manager.saveFinalizedFile(from: temporary, fileName: ""))
    }
}

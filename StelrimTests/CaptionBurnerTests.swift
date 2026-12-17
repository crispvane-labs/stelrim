import CoreGraphics
import XCTest
@testable import Stelrim

final class CaptionBurnerTests: XCTestCase {
    func testStrictlyTwoHighContrastCaptionColorSchemesExist() {
        XCTAssertEqual(CaptionColorScheme.allCases, [.light, .dark])

        // Caption Light Mode: white background, black text
        XCTAssertEqual(CaptionColorScheme.light.backgroundCGColor.components?.prefix(3), [1.0, 1.0, 1.0])
        XCTAssertEqual(CaptionColorScheme.light.textCGColor.components?.prefix(3), [0.0, 0.0, 0.0])

        // Caption Dark Mode: black background, white text
        XCTAssertEqual(CaptionColorScheme.dark.backgroundCGColor.components?.prefix(3), [0.0, 0.0, 0.0])
        XCTAssertEqual(CaptionColorScheme.dark.textCGColor.components?.prefix(3), [1.0, 1.0, 1.0])
    }

    func testSafeZoneLayoutClearsShortsUIAcross720p1080pAnd4K() {
        for preset in VideoResolutionPreset.allCases {
            let layout = CaptionSafeZoneLayout(canvasSize: preset.dimensions)
            XCTAssertGreaterThanOrEqual(layout.bottomMargin / preset.dimensions.height, 0.18)
            XCTAssertGreaterThanOrEqual(layout.rightMargin / preset.dimensions.width, 0.14)
            XCTAssertGreaterThan(layout.cornerRadius, 0)
            XCTAssertLessThan(layout.leftMargin + layout.maxPillWidth + layout.rightMargin, preset.dimensions.width + 1.0)
        }
    }

    func testCaptionTimelineLookupFindsExactActiveSegment() {
        let seg1 = CaptionSegment(startSeconds: 0.0, endSeconds: 2.0, text: "First")
        let seg2 = CaptionSegment(startSeconds: 2.0, endSeconds: 4.5, text: "Second")

        XCTAssertEqual(CaptionTimelineLookup.activeSegment(at: 0.0, in: [seg1, seg2])?.text, "First")
        XCTAssertEqual(CaptionTimelineLookup.activeSegment(at: 1.99, in: [seg1, seg2])?.text, "First")
        XCTAssertEqual(CaptionTimelineLookup.activeSegment(at: 2.0, in: [seg1, seg2])?.text, "Second")
        XCTAssertNil(CaptionTimelineLookup.activeSegment(at: 4.5, in: [seg1, seg2]))
    }

    func testCaptionPillRendererProducesSafeZoneOverlayForMultilingualText() {
        let size = VideoResolutionPreset.p1080.dimensions
        let overlayLight = CaptionPillRenderer.makeOverlayImage(
            text: "Hello 你好 안녕하세요 こんにちは",
            canvasSize: size,
            colorScheme: .light
        )
        let overlayDark = CaptionPillRenderer.makeOverlayImage(
            text: "Dark mode caption",
            canvasSize: size,
            colorScheme: .dark
        )

        XCTAssertNotNil(overlayLight)
        XCTAssertNotNil(overlayDark)
        if let extent = overlayLight?.extent {
            XCTAssertGreaterThan(extent.width, 0)
            XCTAssertGreaterThan(extent.height, 0)
            XCTAssertGreaterThanOrEqual(extent.minY, size.height * 0.18)
            XCTAssertLessThanOrEqual(extent.maxX, size.width * 0.86)
        }
    }
}

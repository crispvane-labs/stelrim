import XCTest
@testable import Stelrim

final class BooleanSearchTests: XCTestCase {
    private let sampleItems: [ShortsLibraryItem] = [
        ShortsLibraryItem(
            fileName: "swift-tutorial-01.mp4",
            createdDateISO: "2026-12-18",
            resolution: "1080p",
            fps: 30,
            codec: "H.264",
            languageCode: "en",
            captionTheme: "dark",
            transcriptText: "Welcome back to SwiftUI recording on macOS"
        ),
        ShortsLibraryItem(
            fileName: "tokyo-vlog-4k.mp4",
            createdDateISO: "2026-12-17",
            resolution: "4K",
            fps: 60,
            codec: "HEVC",
            languageCode: "ja",
            captionTheme: "light",
            transcriptText: "こんにちは Tokyo street food tour"
        ),
        ShortsLibraryItem(
            fileName: "draft-blooper.mp4",
            createdDateISO: "2026-12-16",
            resolution: "720p",
            fps: 30,
            codec: "H.264",
            languageCode: "zh",
            captionTheme: "dark",
            transcriptText: "你好世界 this is a swift blooper"
        )
    ]

    func testBooleanAndOrNotAndParenthesesGrouping() {
        let result = BooleanSearchEngine.filter(
            sampleItems,
            query: "(swift OR tokyo) AND NOT blooper"
        )
        XCTAssertEqual(result.map(\.fileName), ["swift-tutorial-01.mp4", "tokyo-vlog-4k.mp4"])
    }

    func testExactPhraseExclusionAndPrefixWildcard() {
        let phraseMatch = BooleanSearchEngine.filter(sampleItems, query: "\"welcome back\" -blooper")
        XCTAssertEqual(phraseMatch.map(\.fileName), ["swift-tutorial-01.mp4"])

        let prefixMatch = BooleanSearchEngine.filter(sampleItems, query: "record*")
        XCTAssertEqual(prefixMatch.map(\.fileName), ["swift-tutorial-01.mp4"])
    }

    func testFieldQualifiersAndMultilingualMatching() {
        XCTAssertEqual(
            BooleanSearchEngine.filter(sampleItems, query: "res:4k fps:60 theme:light").map(\.fileName),
            ["tokyo-vlog-4k.mp4"]
        )
        XCTAssertEqual(
            BooleanSearchEngine.filter(sampleItems, query: "lang:zh 你好世界").map(\.fileName),
            ["draft-blooper.mp4"]
        )
        XCTAssertEqual(
            BooleanSearchEngine.filter(sampleItems, query: "date:2026-12-18 codec:h264").map(\.fileName),
            ["swift-tutorial-01.mp4"]
        )
    }

    func testMalformedQueriesNeverCrash() {
        let weirdQueries = ["", "   ", "(((", ")))", "AND OR NOT", "\"unclosed phrase", "-"]
        for query in weirdQueries {
            _ = BooleanSearchEngine.filter(sampleItems, query: query)
        }
    }
}

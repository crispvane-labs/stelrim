import Foundation
import XCTest
@testable import Stelrim

private actor MockHTTPTransport: HTTPTransportProtocol {
    private var responses: [(Int, Data)]
    private(set) var recordedRequests: [URLRequest] = []

    init(responses: [(Int, Data)]) {
        self.responses = responses
    }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        recordedRequests.append(request)
        let next = responses.isEmpty ? (500, Data()) : responses.removeFirst()

        let httpResponse = HTTPURLResponse(
            url: request.url ?? URL(string: "https://example.com")!,
            statusCode: next.0,
            httpVersion: "HTTP/1.1",
            headerFields: nil
        )!
        return (next.1, httpResponse)
    }
}

final class CaptionWaterfallTests: XCTestCase {
    func testWaterfallFallsBackFromRateLimitedKey1ToKey2WithoutLeakingSecrets() async throws {
        let whisperSuccessJSON = """
        {
          "segments": [
            { "start": 0.0, "end": 2.4, "text": "Hello world! 你好世界" },
            { "start": 2.5, "end": 5.0, "text": "안녕하세요 こんにちは" }
          ]
        }
        """.data(using: .utf8)!

        let transport = MockHTTPTransport(responses: [
            (429, Data()),
            (200, whisperSuccessJSON)
        ])
        let engine = CaptionWaterfallEngine(transport: transport)

        let entry1 = AIAPIKeyEntry(provider: .gemini, tier: .free, hasSavedKey: true)
        let entry2 = AIAPIKeyEntry(provider: .groq, tier: .free, hasSavedKey: true)
        let secret1 = "secret-top-key-999"
        let secret2 = "secret-fallback-key-888"

        let result = try await engine.generateCaptions(
            audioData: Data([0x01, 0x02, 0x03]),
            language: .autoDetect,
            orderedCredentials: [
                OrderedKeyCredential(entry: entry1, apiKey: secret1),
                OrderedKeyCredential(entry: entry2, apiKey: secret2)
            ]
        )

        XCTAssertEqual(result.usedProviderName, AIProviderKind.groq.displayName)
        XCTAssertEqual(result.segments.count, 2)
        XCTAssertEqual(result.segments[0].text, "Hello world! 你好世界")
        XCTAssertEqual(result.segments[1].text, "안녕하세요 こんにちは")
        XCTAssertEqual(result.attemptLogs.count, 2)
        XCTAssertFalse(result.attemptLogs[0].succeeded)
        XCTAssertTrue(result.attemptLogs[1].succeeded)

        // Verify zero API key leakage in attempt logs
        let combinedLogs = result.attemptLogs.map(\.message).joined(separator: " ")
        XCTAssertFalse(combinedLogs.contains(secret1))
        XCTAssertFalse(combinedLogs.contains(secret2))
    }

    func testEmptyEligibleCredentialsThrowsWithoutSendingNetworkRequests() async {
        let transport = MockHTTPTransport(responses: [])
        let engine = CaptionWaterfallEngine(transport: transport)

        do {
            _ = try await engine.generateCaptions(
                audioData: Data([0x01]),
                language: .english,
                orderedCredentials: []
            )
            XCTFail("Expected noEligibleConsentedKeys error")
        } catch let error as CaptionWaterfallError {
            XCTAssertEqual(error, .noEligibleConsentedKeys)
            let requests = await transport.recordedRequests
            XCTAssertTrue(requests.isEmpty)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testSanitizerStripsControlCharsAndSRTFormatterFormatsMultilingualTimestamps() {
        let dirty = CaptionSegment(startSeconds: 0.0, endSeconds: 2.5, text: "Hello\n\t\u{0007}   世界")
        let clean = CaptionSanitizer.sanitizeSegments([dirty])
        XCTAssertEqual(clean.count, 1)
        XCTAssertEqual(clean[0].text, "Hello 世界")

        let srt = SRTFormatter.format(segments: clean)
        XCTAssertEqual(srt, "1\n00:00:00,000 --> 00:00:02,500\nHello 世界")
    }
}

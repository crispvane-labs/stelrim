import CoreGraphics
import Foundation
import SwiftUI

/// Strictly two high-contrast caption colour schemes (WCAG AAA 21:1).
public enum CaptionColorScheme: String, CaseIterable, Identifiable, Codable, Sendable {
    case light = "light"
    case dark = "dark"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .light:
            return "Caption Light Mode (White bg, Black text)"
        case .dark:
            return "Caption Dark Mode (Black bg, White text)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .light: return "Caption Light"
        case .dark: return "Caption Dark"
        }
    }

    public var backgroundCGColor: CGColor {
        switch self {
        case .light:
            return CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
        case .dark:
            return CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
        }
    }

    public var textCGColor: CGColor {
        switch self {
        case .light:
            return CGColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
        case .dark:
            return CGColor(srgbRed: 1.0, green: 1.0, blue: 1.0, alpha: 1.0)
        }
    }

    public var swiftUIBackground: Color {
        self == .light ? .white : .black
    }

    public var swiftUIForeground: Color {
        self == .light ? .black : .white
    }
}

/// Resolution-proportional YouTube Shorts safe-zone layout keeping captions above mobile UI chrome.
public struct CaptionSafeZoneLayout: Equatable, Sendable {
    public let canvasSize: CGSize
    public let leftMargin: CGFloat
    public let rightMargin: CGFloat
    public let bottomMargin: CGFloat
    public let maxPillWidth: CGFloat
    public let cornerRadius: CGFloat
    public let fontSize: CGFloat
    public let horizontalPadding: CGFloat
    public let verticalPadding: CGFloat

    public init(canvasSize: CGSize) {
        self.canvasSize = canvasSize
        let width = max(1, canvasSize.width)
        let height = max(1, canvasSize.height)

        self.leftMargin = (width * 0.06).rounded()
        // >= 14% right clearance for YouTube Shorts Like/Comment/Share buttons
        self.rightMargin = (width * 0.15).rounded()
        // >= 18% bottom clearance for YouTube Shorts title/channel overlay
        self.bottomMargin = (height * 0.20).rounded()
        self.maxPillWidth = max(100, width - leftMargin - rightMargin)
        self.cornerRadius = max(8, (height * 0.014).rounded())
        self.fontSize = max(18, (width * 0.044).rounded())
        self.horizontalPadding = max(12, (width * 0.032).rounded())
        self.verticalPadding = max(8, (height * 0.012).rounded())
    }
}

public enum CaptionTimelineLookup {
    /// Returns the active caption segment at a given playback timestamp (in seconds).
    public static func activeSegment(at seconds: TimeInterval, in segments: [CaptionSegment]) -> CaptionSegment? {
        guard seconds.isFinite else { return nil }
        return segments.first { segment in
            seconds >= segment.startSeconds && seconds < segment.endSeconds
        }
    }
}

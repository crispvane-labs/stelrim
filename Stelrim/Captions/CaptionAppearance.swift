import AppKit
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

/// Font style choices for live caption preview and burned-in MP4 exports.
public enum CaptionFontStyle: String, CaseIterable, Identifiable, Codable, Sendable {
    case systemSans = "sans"
    case rounded = "rounded"
    case serif = "serif"
    case monospace = "monospace"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .systemSans: return "Sans"
        case .rounded: return "Rounded"
        case .serif: return "Serif"
        case .monospace: return "Mono"
        }
    }

    public var swiftUIDesign: Font.Design {
        switch self {
        case .systemSans: return .default
        case .rounded: return .rounded
        case .serif: return .serif
        case .monospace: return .monospaced
        }
    }

    public func makeNSFont(size: CGFloat) -> NSFont {
        let base = NSFont.systemFont(ofSize: size, weight: .bold)
        let design: NSFontDescriptor.SystemDesign
        switch self {
        case .systemSans:
            return base
        case .rounded:
            design = .rounded
        case .serif:
            design = .serif
        case .monospace:
            design = .monospaced
        }
        if let descriptor = base.fontDescriptor.withDesign(design),
           let styled = NSFont(descriptor: descriptor, size: size) {
            return styled
        }
        return base
    }
}

/// Numeric font size bounds and proportional scaling for live preview and burned-in MP4 exports.
public enum CaptionFontSizeSpec {
    public static let defaultPointSize: Double = 18
    public static let minPointSize: Double = 8
    public static let maxPointSize: Double = 120

    public static func sanitizeNumericInput(_ raw: String) -> String {
        let digitsOnly = raw.filter(\.isNumber)
        return String(digitsOnly.prefix(3))
    }

    public static func resolvedPointSize(from text: String) -> Double {
        guard let parsed = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)),
              parsed.isFinite,
              parsed > 0 else {
            return defaultPointSize
        }
        return min(maxPointSize, max(minPointSize, parsed))
    }

    public static func scaleMultiplier(for pointSize: Double) -> CGFloat {
        let clamped = min(maxPointSize, max(minPointSize, pointSize.isFinite ? pointSize : defaultPointSize))
        return CGFloat(clamped / defaultPointSize)
    }
}

/// Normalized caption center position inside the 9:16 stage (x: 0...1 left-to-right, y: 0...1 top-to-bottom).
public struct CaptionNormalizedPosition: Codable, Equatable, Sendable {
    public var x: Double
    public var y: Double

    /// Default position: horizontally balanced inside safe zone, vertically above the bottom 18% YouTube Shorts UI chrome.
    public static let `default` = CaptionNormalizedPosition(x: 0.46, y: 0.74)

    public init(x: Double, y: Double) {
        self.x = min(0.92, max(0.08, x.isFinite ? x : Self.default.x))
        self.y = min(0.92, max(0.08, y.isFinite ? y : Self.default.y))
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

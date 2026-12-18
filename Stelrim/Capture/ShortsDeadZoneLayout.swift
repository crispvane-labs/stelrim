import CoreGraphics
import Foundation

/// Dynamic YouTube Shorts mobile UI danger-zone geometry calibrated from Pixel 11 Pro XL (Android) & iPhone 9:16 layouts.
/// Highlights the bottom Profile Name / Share button / Mobile Nav area and right Like / Comment / Save / Share / Remix column.
public struct ShortsDeadZoneLayout: Equatable, Sendable {
    public static let bottomZoneTopFraction: CGFloat = 0.74
    public static let rightZoneWidthFraction: CGFloat = 0.165
    public static let rightZoneTopFraction: CGFloat = 0.52

    public let stageSize: CGSize
    public let stageInset: CGFloat

    public init(stageSize: CGSize, stageInset: CGFloat = 10) {
        self.stageSize = stageSize
        self.stageInset = stageInset
    }

    public var bottomDeadZoneRect: CGRect {
        let top = stageSize.height * Self.bottomZoneTopFraction
        return CGRect(x: 0, y: top, width: stageSize.width, height: max(0, stageSize.height - top))
    }

    public var rightDeadZoneRect: CGRect {
        let width = stageSize.width * Self.rightZoneWidthFraction
        let top = stageSize.height * Self.rightZoneTopFraction
        let bottom = stageSize.height * Self.bottomZoneTopFraction
        return CGRect(x: stageSize.width - width, y: top, width: width, height: max(0, bottom - top))
    }
}

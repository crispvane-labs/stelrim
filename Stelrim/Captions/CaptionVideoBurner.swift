import AppKit
import AVFoundation
import CoreGraphics
import CoreImage
import Foundation

public enum CaptionBurnError: Error, LocalizedError, Sendable {
    case noVideoTrackFound
    case noSegmentsToBurn
    case exportSessionCreationFailed
    case exportFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noVideoTrackFound:
            return "Could not locate a video track in the selected MP4."
        case .noSegmentsToBurn:
            return "Generate AI captions before burning them onto the video."
        case .exportSessionCreationFailed:
            return "Unable to create MP4 export session for burned-in captions."
        case .exportFailed(let detail):
            return "Burning captions into MP4 failed: \(detail)"
        }
    }
}

/// Renders a crisp 4-rounded-corner caption pill into a CoreImage overlay positioned in the Shorts safe zone.
public enum CaptionPillRenderer {
    public static func makeOverlayImage(
        text: String,
        canvasSize: CGSize,
        colorScheme: CaptionColorScheme,
        normalizedPosition: CaptionNormalizedPosition = .default,
        fontStyle: CaptionFontStyle = .systemSans,
        fontSizePoints: Double = CaptionFontSizeSpec.defaultPointSize
    ) -> CIImage? {
        let cleanText = CaptionSanitizer.sanitizeText(text)
        guard !cleanText.isEmpty, canvasSize.width > 0, canvasSize.height > 0 else { return nil }

        let layout = CaptionSafeZoneLayout(canvasSize: canvasSize)
        let paragraphStyle = NSMutableParagraphStyle()
        paragraphStyle.alignment = .center
        paragraphStyle.lineBreakMode = .byWordWrapping

        let scaledPointSize = max(12, (layout.fontSize * CaptionFontSizeSpec.scaleMultiplier(for: fontSizePoints)).rounded())
        let font = fontStyle.makeNSFont(size: scaledPointSize)
        let textColor = NSColor(cgColor: colorScheme.textCGColor) ?? (colorScheme == .light ? .black : .white)

        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: textColor,
            .paragraphStyle: paragraphStyle
        ]

        let maxTextWidth = max(40, layout.maxPillWidth - (layout.horizontalPadding * 2))
        let attributed = NSAttributedString(string: cleanText, attributes: attributes)
        let bounding = attributed.boundingRect(
            with: CGSize(width: maxTextWidth, height: canvasSize.height * 0.35),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )

        let textWidth = ceil(bounding.width)
        let textHeight = ceil(bounding.height)
        let pillWidth = min(layout.maxPillWidth, textWidth + (layout.horizontalPadding * 2))
        let pillHeight = textHeight + (layout.verticalPadding * 2)

        let pixelWidth = max(1, Int(ceil(pillWidth)))
        let pixelHeight = max(1, Int(ceil(pillHeight)))

        guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: nil,
                width: pixelWidth,
                height: pixelHeight,
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ) else {
            return nil
        }

        let pillRect = CGRect(x: 0, y: 0, width: CGFloat(pixelWidth), height: CGFloat(pixelHeight))
        let radius = min(layout.cornerRadius, min(pillRect.width, pillRect.height) / 2.0)
        let roundedPath = CGPath(
            roundedRect: pillRect,
            cornerWidth: radius,
            cornerHeight: radius,
            transform: nil
        )

        context.setFillColor(colorScheme.backgroundCGColor)
        context.addPath(roundedPath)
        context.fillPath()

        // Draw multilingual text centered inside the rounded pill using AppKit NSGraphicsContext.
        let nsContext = NSGraphicsContext(cgContext: context, flipped: false)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = nsContext
        let textDrawRect = CGRect(
            x: (pillRect.width - textWidth) / 2.0,
            y: (pillRect.height - textHeight) / 2.0,
            width: textWidth,
            height: textHeight
        )
        attributed.draw(with: textDrawRect, options: [.usesLineFragmentOrigin, .usesFontLeading])
        NSGraphicsContext.restoreGraphicsState()

        guard let cgImage = context.makeImage() else { return nil }

        // Position pill at the user's chosen normalized position (converting top-down y to CoreImage bottom-up y)
        // while clamping cleanly inside the canvas bounds so captions never clip off-frame.
        let centerX = canvasSize.width * CGFloat(normalizedPosition.x)
        let centerYBottomUp = canvasSize.height * CGFloat(1.0 - normalizedPosition.y)
        let rawOriginX = centerX - (pillRect.width / 2.0)
        let rawOriginY = centerYBottomUp - (pillRect.height / 2.0)
        let clampedX = min(max(layout.leftMargin * 0.5, rawOriginX), max(0, canvasSize.width - pillRect.width - layout.leftMargin * 0.5))
        let clampedY = min(max(layout.verticalPadding, rawOriginY), max(0, canvasSize.height - pillRect.height - layout.verticalPadding))
        return CIImage(cgImage: cgImage)
            .transformed(by: CGAffineTransform(translationX: clampedX.rounded(), y: clampedY.rounded()))
    }
}

/// Burns timed 4-rounded-corner Light/Dark captions directly into a Fast Start MP4 preserving 48 kHz audio.
public enum CaptionVideoBurner {
    public static func burnCaptions(
        sourceVideoURL: URL,
        outputVideoURL: URL,
        segments: [CaptionSegment],
        colorScheme: CaptionColorScheme,
        normalizedPosition: CaptionNormalizedPosition = .default,
        fontStyle: CaptionFontStyle = .systemSans,
        fontSizePoints: Double = CaptionFontSizeSpec.defaultPointSize
    ) async throws -> URL {
        let sanitizedSegments = CaptionSanitizer.sanitizeSegments(segments)
        guard !sanitizedSegments.isEmpty else {
            throw CaptionBurnError.noSegmentsToBurn
        }

        let asset = AVURLAsset(url: sourceVideoURL)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        guard let firstVideoTrack = videoTracks.first else {
            throw CaptionBurnError.noVideoTrackFound
        }

        let naturalSize = try await firstVideoTrack.load(.naturalSize)
        let preferredTransform = try await firstVideoTrack.load(.preferredTransform)
        let transformedRect = CGRect(origin: .zero, size: naturalSize).applying(preferredTransform)
        let renderSize = CGSize(width: abs(transformedRect.width), height: abs(transformedRect.height))

        // Pre-render each unique caption segment once for fast, stutter-free export.
        var renderedCache: [UUID: CIImage] = [:]
        for segment in sanitizedSegments {
            if let overlay = CaptionPillRenderer.makeOverlayImage(
                text: segment.text,
                canvasSize: renderSize,
                colorScheme: colorScheme,
                normalizedPosition: normalizedPosition,
                fontStyle: fontStyle,
                fontSizePoints: fontSizePoints
            ) {
                renderedCache[segment.id] = overlay
            }
        }
        let immutableCache = renderedCache

        let videoComposition = try await AVMutableVideoComposition.videoComposition(
            with: asset,
            applyingCIFiltersWithHandler: { request in
                let timeSeconds = request.compositionTime.seconds
                let baseImage = request.sourceImage.clampedToExtent()

                if let active = CaptionTimelineLookup.activeSegment(at: timeSeconds, in: sanitizedSegments),
                   let pillOverlay = immutableCache[active.id] {
                    let composited = pillOverlay
                        .composited(over: baseImage)
                        .cropped(to: request.sourceImage.extent)
                    request.finish(with: composited, context: nil)
                } else {
                    request.finish(with: request.sourceImage, context: nil)
                }
            }
        )

        if FileManager.default.fileExists(atPath: outputVideoURL.path) {
            try FileManager.default.removeItem(at: outputVideoURL)
        }

        guard let exportSession = AVAssetExportSession(
            asset: asset,
            presetName: AVAssetExportPresetHighestQuality
        ) else {
            throw CaptionBurnError.exportSessionCreationFailed
        }

        exportSession.videoComposition = videoComposition
        exportSession.shouldOptimizeForNetworkUse = true

        do {
            try await exportSession.export(to: outputVideoURL, as: .mp4)
        } catch {
            throw CaptionBurnError.exportFailed(error.localizedDescription)
        }

        return outputVideoURL
    }
}

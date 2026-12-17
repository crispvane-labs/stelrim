import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
public final class CaptionGenerationController: ObservableObject {
    public static let captionsEnabledKey = "stelrim.captions.enabled.v1"
    public static let languageStorageKey = "stelrim.captions.language.v1"
    public static let colorSchemeStorageKey = "stelrim.captions.colorScheme.v1"
    public static let fontStyleStorageKey = "stelrim.captions.fontStyle.v1"
    public static let fontSizePointsStorageKey = "stelrim.captions.fontSizePoints.v1"
    public static let positionXStorageKey = "stelrim.captions.posX.v1"
    public static let positionYStorageKey = "stelrim.captions.posY.v1"
    public static let customCaptionTextStorageKey = "stelrim.captions.customText.v1"

    @Published public var captionsEnabled: Bool {
        didSet { userDefaults.set(captionsEnabled, forKey: Self.captionsEnabledKey) }
    }
    @Published public var selectedLanguage: CaptionLanguageOption {
        didSet { userDefaults.set(selectedLanguage.rawValue, forKey: Self.languageStorageKey) }
    }
    @Published public var selectedColorScheme: CaptionColorScheme {
        didSet { userDefaults.set(selectedColorScheme.rawValue, forKey: Self.colorSchemeStorageKey) }
    }
    @Published public var selectedFontStyle: CaptionFontStyle {
        didSet { userDefaults.set(selectedFontStyle.rawValue, forKey: Self.fontStyleStorageKey) }
    }
    @Published public var captionFontSizeText: String {
        didSet {
            let sanitized = CaptionFontSizeSpec.sanitizeNumericInput(captionFontSizeText)
            if sanitized != captionFontSizeText {
                captionFontSizeText = sanitized
                return
            }
            if !sanitized.isEmpty {
                userDefaults.set(sanitized, forKey: Self.fontSizePointsStorageKey)
            }
        }
    }

    public var resolvedFontSizePoints: Double {
        CaptionFontSizeSpec.resolvedPointSize(from: captionFontSizeText)
    }
    @Published public var captionPosition: CaptionNormalizedPosition {
        didSet {
            userDefaults.set(captionPosition.x, forKey: Self.positionXStorageKey)
            userDefaults.set(captionPosition.y, forKey: Self.positionYStorageKey)
        }
    }
    @Published public var customCaptionText: String {
        didSet { userDefaults.set(customCaptionText, forKey: Self.customCaptionTextStorageKey) }
    }

    @Published public private(set) var isGenerating: Bool = false
    @Published public private(set) var isBurning: Bool = false
    @Published public private(set) var result: CaptionGenerationResult?
    @Published public private(set) var lastSourceVideoURL: URL?
    @Published public private(set) var statusMessage: String = "Enter captions above or configure AI API keys below."
    @Published public private(set) var errorMessage: String?

    private let engine: CaptionWaterfallEngine
    private let userDefaults: UserDefaults

    public init(
        engine: CaptionWaterfallEngine = CaptionWaterfallEngine(),
        userDefaults: UserDefaults = .standard
    ) {
        self.engine = engine
        self.userDefaults = userDefaults

        if userDefaults.object(forKey: Self.captionsEnabledKey) != nil {
            self.captionsEnabled = userDefaults.bool(forKey: Self.captionsEnabledKey)
        } else {
            self.captionsEnabled = true
        }

        if let rawLang = userDefaults.string(forKey: Self.languageStorageKey),
           let storedLang = CaptionLanguageOption(rawValue: rawLang) {
            self.selectedLanguage = storedLang
        } else {
            self.selectedLanguage = .autoDetect
        }

        if let rawScheme = userDefaults.string(forKey: Self.colorSchemeStorageKey),
           let storedScheme = CaptionColorScheme(rawValue: rawScheme) {
            self.selectedColorScheme = storedScheme
        } else {
            self.selectedColorScheme = .dark
        }

        if let rawFontStyle = userDefaults.string(forKey: Self.fontStyleStorageKey),
           let storedStyle = CaptionFontStyle(rawValue: rawFontStyle) {
            self.selectedFontStyle = storedStyle
        } else {
            self.selectedFontStyle = .systemSans
        }

        if let storedFontSize = userDefaults.string(forKey: Self.fontSizePointsStorageKey),
           !CaptionFontSizeSpec.sanitizeNumericInput(storedFontSize).isEmpty {
            self.captionFontSizeText = CaptionFontSizeSpec.sanitizeNumericInput(storedFontSize)
        } else {
            self.captionFontSizeText = String(Int(CaptionFontSizeSpec.defaultPointSize))
        }

        if userDefaults.object(forKey: Self.positionXStorageKey) != nil,
           userDefaults.object(forKey: Self.positionYStorageKey) != nil {
            self.captionPosition = CaptionNormalizedPosition(
                x: userDefaults.double(forKey: Self.positionXStorageKey),
                y: userDefaults.double(forKey: Self.positionYStorageKey)
            )
        } else {
            self.captionPosition = .default
        }

        self.customCaptionText = userDefaults.string(forKey: Self.customCaptionTextStorageKey) ?? ""
    }

    public func generateCaptions(
        for videoURL: URL,
        using keyManager: AIKeyChainManager
    ) async {
        guard !isGenerating else { return }
        errorMessage = nil

        let eligibleEntries = keyManager.orderedEligibleEntries()
        let credentials: [OrderedKeyCredential] = eligibleEntries.compactMap { entry in
            guard let secret = keyManager.loadAPIKey(for: entry.id), !secret.isEmpty else {
                return nil
            }
            return OrderedKeyCredential(entry: entry, apiKey: secret)
        }

        guard !credentials.isEmpty else {
            errorMessage = CaptionWaterfallError.noEligibleConsentedKeys.localizedDescription
            statusMessage = "AI captions blocked (no consented key ready)."
            return
        }

        isGenerating = true
        lastSourceVideoURL = videoURL
        statusMessage = "Extracting audio-only track (video stays on Mac)…"

        do {
            let extracted = try await AudioTrackExtractor.extractAudioOnlyData(from: videoURL)
            statusMessage = "Transcribing audio (Free keys first, then Paid fallback)…"

            let generationResult = try await engine.generateCaptions(
                audioData: extracted.data,
                mimeType: extracted.mimeType,
                fileExtension: extracted.fileExtension,
                language: selectedLanguage,
                orderedCredentials: credentials
            )
            result = generationResult
            statusMessage = "Generated \(generationResult.segments.count) AI captions via \(generationResult.usedProviderName) (\(generationResult.usedTierName))."
        } catch {
            errorMessage = error.localizedDescription
            statusMessage = "Caption generation failed."
        }

        isGenerating = false
    }

    public func exportSRT() {
        guard let result, !result.segments.isEmpty else { return }
        let srtContent = SRTFormatter.format(segments: result.segments)

        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "srt") ?? .plainText]
        panel.nameFieldStringValue = "Stelrim-Captions.srt"
        panel.title = "Export Captions (.srt)"

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try srtContent.write(to: url, atomically: true, encoding: .utf8)
                statusMessage = "Exported \(url.lastPathComponent)"
                errorMessage = nil
            } catch {
                errorMessage = "Could not export .srt: \(error.localizedDescription)"
            }
        }
    }

    public func burnCaptionsAndPromptSave(fallbackVideoURL: URL?) async {
        guard !isBurning, !isGenerating else { return }
        guard captionsEnabled else {
            errorMessage = "Enable the Captions checkbox first to burn captions onto the video."
            return
        }
        guard let result, !result.segments.isEmpty else {
            errorMessage = CaptionBurnError.noSegmentsToBurn.localizedDescription
            return
        }
        guard let sourceURL = lastSourceVideoURL ?? fallbackVideoURL else {
            errorMessage = "No source MP4 available. Record or select an MP4 first."
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.canCreateDirectories = true
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        panel.nameFieldStringValue = "\(baseName)-captioned-\(selectedColorScheme.rawValue).mp4"
        panel.title = "Save Captioned YouTube Short (.mp4)"

        guard panel.runModal() == .OK, let destinationURL = panel.url else {
            statusMessage = "Caption burn cancelled."
            return
        }

        isBurning = true
        errorMessage = nil
        statusMessage = "Burning 4-rounded-corner \(selectedColorScheme.shortLabel) captions into Fast Start MP4…"

        do {
            _ = try await CaptionVideoBurner.burnCaptions(
                sourceVideoURL: sourceURL,
                outputVideoURL: destinationURL,
                segments: result.segments,
                colorScheme: selectedColorScheme,
                normalizedPosition: captionPosition,
                fontStyle: selectedFontStyle,
                fontSizePoints: resolvedFontSizePoints
            )
            statusMessage = "Saved captioned Short: \(destinationURL.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
            statusMessage = "Caption burn failed."
        }

        isBurning = false
    }
}

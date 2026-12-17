import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
public final class CaptionGenerationController: ObservableObject {
    @Published public var selectedLanguage: CaptionLanguageOption = .autoDetect
    @Published public var selectedColorScheme: CaptionColorScheme = .dark
    @Published public private(set) var isGenerating: Bool = false
    @Published public private(set) var isBurning: Bool = false
    @Published public private(set) var result: CaptionGenerationResult?
    @Published public private(set) var lastSourceVideoURL: URL?
    @Published public private(set) var statusMessage: String = "Record or select an MP4 to generate AI captions."
    @Published public private(set) var errorMessage: String?

    private let engine: CaptionWaterfallEngine

    public init(engine: CaptionWaterfallEngine = CaptionWaterfallEngine()) {
        self.engine = engine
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
            statusMessage = "Transcribing audio via top-priority AI key…"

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

    public func pickMP4AndGenerateCaptions(using keyManager: AIKeyChainManager) async {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.mpeg4Movie]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.title = "Choose a Recorded MP4 to Caption"

        if panel.runModal() == .OK, let url = panel.url {
            await generateCaptions(for: url, using: keyManager)
        }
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
                colorScheme: selectedColorScheme
            )
            statusMessage = "Saved captioned Short: \(destinationURL.lastPathComponent)"
        } catch {
            errorMessage = error.localizedDescription
            statusMessage = "Caption burn failed."
        }

        isBurning = false
    }
}

import AVFoundation
import Foundation

public enum AudioExtractionError: Error, LocalizedError, Sendable {
    case noAudioTrackFound
    case exportSessionCreationFailed
    case exportFailed(String)

    public var errorDescription: String? {
        switch self {
        case .noAudioTrackFound:
            return "This MP4 has no audio track to transcribe. Record with a microphone unmuted first."
        case .exportSessionCreationFailed:
            return "Unable to initialize audio-only extractor for this recording."
        case .exportFailed(let detail):
            return "Audio-only extraction failed: \(detail)"
        }
    }
}

/// Extracts only the compressed M4A narration track from a recorded MP4 so video frames never leave the Mac.
public enum AudioTrackExtractor {
    public static func extractAudioOnlyData(from videoURL: URL) async throws -> (data: Data, mimeType: String, fileExtension: String) {
        let asset = AVURLAsset(url: videoURL)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        guard !audioTracks.isEmpty else {
            throw AudioExtractionError.noAudioTrackFound
        }

        let tempURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("stelrim-audio-\(UUID().uuidString).m4a")
        defer {
            try? FileManager.default.removeItem(at: tempURL)
        }

        guard let exportSession = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw AudioExtractionError.exportSessionCreationFailed
        }

        do {
            try await exportSession.export(to: tempURL, as: .m4a)
        } catch {
            throw AudioExtractionError.exportFailed(error.localizedDescription)
        }

        let data = try Data(contentsOf: tempURL)
        return (data: data, mimeType: "audio/mp4", fileExtension: "m4a")
    }
}

import AppKit
import AVFoundation
import SwiftUI

final class NetworkPlayerContainerView: NSView {
    let playerLayer = AVPlayerLayer()

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        layer = CALayer()
        layer?.backgroundColor = NSColor.black.cgColor
        playerLayer.videoGravity = .resizeAspectFill
        layer?.addSublayer(playerLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }
}

struct NetworkHLSPlayerView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> NetworkPlayerContainerView {
        let view = NetworkPlayerContainerView()
        let player = AVPlayer(url: url)
        player.isMuted = true
        player.play()
        view.playerLayer.player = player
        return view
    }

    func updateNSView(_ nsView: NetworkPlayerContainerView, context: Context) {
        if let currentAsset = nsView.playerLayer.player?.currentItem?.asset as? AVURLAsset,
           currentAsset.url == url {
            return
        }
        nsView.playerLayer.player?.pause()
        let player = AVPlayer(url: url)
        player.isMuted = true
        player.play()
        nsView.playerLayer.player = player
    }

    static func dismantleNSView(_ nsView: NetworkPlayerContainerView, coordinator: ()) {
        nsView.playerLayer.player?.pause()
        nsView.playerLayer.player = nil
    }
}

struct NetworkCameraStageView: View {
    let source: NetworkCameraSource
    let onReturnToNativeCamera: () -> Void

    var body: some View {
        ZStack {
            if source.protocolKind == .hlsLocalBridge,
               let url = URL(string: source.streamURLString) {
                NetworkHLSPlayerView(url: url)
            } else {
                Color.black.opacity(0.92)
                VStack(spacing: 12) {
                    Image(systemName: "network")
                        .font(.system(size: 34))
                        .foregroundStyle(.white)
                    Text(source.name)
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text(source.sanitizedDisplayURL)
                        .font(.caption2.monospaced())
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                    Text("macOS AVFoundation plays local HLS (.m3u8) streams natively inside the App Sandbox. For raw rtsp:// feeds (e.g., Scrypted/Homebridge Ring bridge), expose an HLS .m3u8 URL or local CMIOExtension virtual camera.")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                }
            }

            VStack {
                HStack {
                    Label(source.name, systemImage: "wifi")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.7), in: Capsule())
                    Spacer()
                    Button("Native Cam") {
                        onReturnToNativeCamera()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(12)
                Spacer()
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct NetworkCamerasView: View {
    @ObservedObject var store: NetworkCameraStore
    @Environment(\.dismiss) private var dismiss

    @State private var nameInput: String = ""
    @State private var urlInput: String = ""
    @State private var validationError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Local Network & Bridged Ring Cameras")
                        .font(.title2.bold())
                    Text("Connect local Homebridge/Scrypted Ring bridges (.m3u8 / rtsp://) or local IP/tablet streams safely inside the Mac App Sandbox.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }

            VStack(alignment: .leading, spacing: 8) {
                TextField("Camera Name (e.g. Front Door Ring Bridge)", text: $nameInput)
                    .textFieldStyle(.roundedBorder)

                HStack(spacing: 8) {
                    TextField("Stream URL (e.g. http://192.168.1.50:8080/live.m3u8 or rtsp://...)", text: $urlInput)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        addCamera()
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .buttonStyle(.borderedProminent)
                }

                if let validationError {
                    Text(validationError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
            .padding(12)
            .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))

            if store.cameras.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "video.badge.waveform")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("No Local Network Cameras Saved")
                        .font(.headline)
                    Text("Add a local LAN HLS (.m3u8) or RTSP stream above. Amazon Ring cameras require a local Homebridge or Scrypted bridge to stay compliant with Amazon Terms and Apple App Sandbox.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 440)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(store.cameras) { cam in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(cam.name)
                                    .font(.headline)
                                Text(cam.sanitizedDisplayURL)
                                    .font(.caption2.monospaced())
                                    .foregroundStyle(.secondary)
                                Text(cam.protocolKind.displayName)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if store.activeNetworkCameraID == cam.id {
                                Button("Active") {
                                    store.activeNetworkCameraID = nil
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(.green)
                                .controlSize(.small)
                            } else {
                                Button("Use Feed") {
                                    store.activeNetworkCameraID = cam.id
                                    dismiss()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            Button(role: .destructive) {
                                store.deleteCamera(id: cam.id)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Delete \(cam.name)")
                        }
                        .padding(.vertical, 4)
                    }
                }
                .listStyle(.inset)
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }
        }
        .padding(24)
        .frame(minWidth: 620, minHeight: 440)
    }

    private func addCamera() {
        do {
            _ = try store.addCamera(name: nameInput, urlString: urlInput)
            nameInput = ""
            urlInput = ""
            validationError = nil
        } catch {
            validationError = error.localizedDescription
        }
    }
}

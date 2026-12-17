import SwiftUI

struct ContentView: View {
    @ObservedObject var themeManager: AppThemeManager
    @ObservedObject var aiKeyManager: AIKeyChainManager
    @ObservedObject var libraryStore: ShortsLibraryStore
    @Binding var selectedHelpTopic: HelpTopic?
    @Binding var isShowingAIKeysSheet: Bool
    @Binding var isShowingLibrarySearchSheet: Bool
    @StateObject private var captureController = VerticalCaptureController()
    @StateObject private var captionController = CaptionGenerationController()
    @StateObject private var networkCameraStore = NetworkCameraStore()
    @State private var isShowingNetworkCamerasSheet = false

    private var formattedElapsed: String {
        let total = Int(captureController.elapsedSeconds)
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%02d:%02d", minutes, seconds)
    }

    private var durationStatus: ShortsDurationStatus {
        ShortsDurationStatus.evaluate(seconds: captureController.elapsedSeconds)
    }

    var body: some View {
        HStack(spacing: 24) {
            // Strict 9:16 Vertical YouTube Shorts Stage
            ZStack {
                if let activeNetCam = networkCameraStore.activeCamera {
                    NetworkCameraStageView(
                        source: activeNetCam,
                        onReturnToNativeCamera: {
                            networkCameraStore.activeNetworkCameraID = nil
                        }
                    )
                } else if captureController.discoveryService.authorizationState == .authorized {
                    CameraPreviewView(session: captureController.session)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .fill(Color.black.opacity(0.9))
                        .overlay(
                            VStack(spacing: 12) {
                                Image(systemName: "video.slash.fill")
                                    .font(.system(size: 34))
                                    .foregroundStyle(.white)
                                Text("Camera Preview Unavailable")
                                    .font(.headline)
                                    .foregroundStyle(.white)
                                Text("Grant macOS Camera permission to preview and record 9:16 vertical Shorts.")
                                    .font(.caption)
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.white.opacity(0.75))
                                    .padding(.horizontal, 16)
                                Button("Open Camera Privacy Settings") {
                                    captureController.openSystemCameraPrivacySettings()
                                }
                                .buttonStyle(.borderedProminent)
                            }
                        )
                }

                // Optional YouTube Shorts Mobile Safe-Zone Overlay
                if captureController.showSafeZoneGuides {
                    GeometryReader { geo in
                        ZStack(alignment: .bottomLeading) {
                            // Bottom 18% Shorts title/channel UI zone
                            Rectangle()
                                .fill(Color.yellow.opacity(0.14))
                                .frame(height: geo.size.height * 0.18)
                                .overlay(alignment: .top) {
                                    Text("Shorts Mobile UI Overlay Zone (Keep Captions Above)")
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(.yellow)
                                        .padding(.top, 4)
                                }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                }

                // Live 4-Rounded-Corner Caption Preview Pill (Positioned in YouTube Shorts Safe Zone)
                GeometryReader { geo in
                    let previewText = captionController.result?.segments.first?.text ?? "Rounded Shorts caption preview"
                    VStack {
                        Spacer()
                        HStack {
                            Spacer(minLength: geo.size.width * 0.06)
                            Text(previewText)
                                .font(.system(size: max(11, geo.size.width * 0.044), weight: .bold))
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .foregroundStyle(captionController.selectedColorScheme.swiftUIForeground)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(captionController.selectedColorScheme.swiftUIBackground)
                                )
                            Spacer(minLength: geo.size.width * 0.15)
                        }
                        .padding(.bottom, geo.size.height * 0.20)
                    }
                    .allowsHitTesting(false)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                // Live Recording Badge & Timer
                if captureController.isRecording {
                    VStack {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(Color.red)
                                .frame(width: 10, height: 10)
                            Text("\(formattedElapsed) / 03:00")
                                .font(.system(.caption, design: .monospaced).bold())
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(Color.black.opacity(0.75), in: Capsule())
                        .padding(.top, 12)
                        Spacer()
                    }
                }
            }
            .aspectRatio(9.0 / 16.0, contentMode: .fit)
            .frame(minHeight: 460)
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(captureController.isRecording ? Color.red : Color.secondary.opacity(0.35), lineWidth: captureController.isRecording ? 2.5 : 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityLabel("9 by 16 vertical video preview stage")

            // Controls Sidebar
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Stelrim")
                            .font(.largeTitle.bold())
                        Text("9:16 YouTube Shorts Recorder")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Divider()

                    // Camera Picker
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Camera Source")
                                .font(.headline)
                            Spacer()
                            Button {
                                captureController.discoveryService.refreshCameras()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .buttonStyle(.borderless)
                            .disabled(captureController.isRecording)
                            .accessibilityLabel("Refresh camera list")
                        }

                        if captureController.discoveryService.cameras.isEmpty {
                            Text("No cameras detected")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("Camera Source", selection: Binding(
                                get: { captureController.selectedCameraID ?? captureController.discoveryService.cameras.first?.id ?? "" },
                                set: { captureController.selectCamera($0) }
                            )) {
                                ForEach(captureController.discoveryService.cameras) { cam in
                                    Text(cam.localizedName).tag(cam.id)
                                }
                            }
                            .labelsHidden()
                            .disabled(captureController.isRecording)
                        }

                        Button {
                            isShowingNetworkCamerasSheet = true
                        } label: {
                            Label(
                                networkCameraStore.cameras.isEmpty
                                    ? "Network / Ring Bridge Cameras…"
                                    : "Network / Ring Bridge Cameras (\(networkCameraStore.cameras.count))",
                                systemImage: "network"
                            )
                            .frame(maxWidth: .infinity, minHeight: 24)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .disabled(captureController.isRecording)
                        .accessibilityHint("Configure local RTSP or HLS network camera streams such as Homebridge or Scrypted Ring bridges")
                    }

                    // Microphone Source & Live VU Meter
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Microphone Source")
                                .font(.headline)
                            Spacer()
                            Button {
                                captureController.microphoneDiscoveryService.refreshMicrophones()
                            } label: {
                                Image(systemName: "arrow.clockwise")
                            }
                            .buttonStyle(.borderless)
                            .disabled(captureController.isRecording)
                            .accessibilityLabel("Refresh microphone list")
                        }

                        if captureController.microphoneDiscoveryService.authorizationState == .denied ||
                           captureController.microphoneDiscoveryService.authorizationState == .restricted {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Microphone permission denied. Recording will be video-only until enabled.")
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                                Button("Open Microphone Privacy Settings") {
                                    captureController.microphoneDiscoveryService.openSystemMicrophonePrivacySettings()
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                        } else if captureController.microphoneDiscoveryService.microphones.isEmpty {
                            Text("No microphones detected")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            Picker("Microphone Source", selection: Binding(
                                get: { captureController.selectedMicrophoneID ?? captureController.microphoneDiscoveryService.microphones.first?.id ?? "" },
                                set: { captureController.selectMicrophone($0) }
                            )) {
                                ForEach(captureController.microphoneDiscoveryService.microphones) { mic in
                                    Text(mic.localizedName).tag(mic.id)
                                }
                            }
                            .labelsHidden()
                            .disabled(captureController.isRecording)

                            // Live VU Meter
                            HStack(spacing: 8) {
                                Image(systemName: captureController.audioSettings.isMuted ? "mic.slash.fill" : "mic.fill")
                                    .foregroundStyle(captureController.audioSettings.isMuted ? Color.secondary : Color.green)
                                ProgressView(value: captureController.liveAudioLevel, total: 1.0)
                                    .tint(captureController.liveAudioLevel > 0.85 ? .red : .green)
                                    .accessibilityLabel("Live microphone input level")
                            }

                            Picker("Audio Channels (48 kHz AAC)", selection: $captureController.audioSettings.channelMode) {
                                ForEach(AudioChannelMode.allCases) { mode in
                                    Text(mode.displayLabel).tag(mode)
                                }
                            }
                            .pickerStyle(.segmented)
                            .disabled(captureController.isRecording || captureController.audioSettings.isMuted)

                            Toggle("Mute Microphone (Record Video Only)", isOn: $captureController.audioSettings.isMuted)
                                .font(.callout)
                                .disabled(captureController.isRecording)
                        }
                    }

                    Divider()

                    // Resolution, Frame Rate & Codec
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Output Format (9:16 MP4)")
                            .font(.headline)

                        Picker("Resolution", selection: $captureController.settings.resolution) {
                            ForEach(VideoResolutionPreset.allCases) { preset in
                                Text(preset.displayLabel).tag(preset)
                            }
                        }
                        .disabled(captureController.isRecording)

                        Picker("Frame Rate", selection: $captureController.settings.frameRate) {
                            ForEach(VideoFrameRate.allCases) { rate in
                                Text(rate.displayLabel).tag(rate)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(captureController.isRecording)

                        Picker("Codec", selection: $captureController.settings.codec) {
                            ForEach(VideoCodecOption.allCases) { codec in
                                Text(codec.displayLabel).tag(codec)
                            }
                        }
                        .disabled(captureController.isRecording)

                        Toggle("Show Shorts Mobile Safe-Zone Guide", isOn: $captureController.showSafeZoneGuides)
                            .font(.callout)
                    }

                    Divider()

                    // Record / Stop Primary CTA
                    VStack(alignment: .leading, spacing: 8) {
                        if captureController.isRecording {
                            Button(role: .destructive) {
                                Task {
                                    await captureController.stopRecordingAndPromptSave()
                                }
                            } label: {
                                Label("Stop & Save MP4 (\(formattedElapsed))", systemImage: "stop.circle.fill")
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                            .accessibilityHint("Stops recording and opens the Save dialog for your vertical MP4 file")

                            Text(durationStatus.statusLabel)
                                .font(.caption.bold())
                                .foregroundStyle(durationStatus == .exceedsShortsLimit ? .orange : .secondary)
                        } else {
                            Button {
                                captureController.startRecording()
                            } label: {
                                Label("Start 9:16 Recording", systemImage: "record.circle")
                                    .frame(maxWidth: .infinity, minHeight: 32)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(captureController.discoveryService.authorizationState != .authorized || captureController.discoveryService.cameras.isEmpty)
                            .accessibilityHint("Starts recording a 9 by 16 vertical MP4 video locally on your Mac")
                        }

                        Text(captureController.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let error = captureController.errorMessage {
                            Text(error)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    Divider()

                    // Feature 4: Multilingual Audio-Only AI Captions & Waterfall Fallback
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("AI Captions (Audio-Only)")
                                .font(.headline)
                            Spacer()
                            if captionController.result != nil {
                                Text("AI-Generated")
                                    .font(.caption2.bold())
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Color.accentColor.opacity(0.18), in: Capsule())
                            }
                        }

                        Picker("Caption Language", selection: $captionController.selectedLanguage) {
                            ForEach(CaptionLanguageOption.allCases) { lang in
                                Text(lang.displayName).tag(lang)
                            }
                        }
                        .disabled(captionController.isGenerating || captionController.isBurning)

                        Picker("Caption Colour Scheme", selection: $captionController.selectedColorScheme) {
                            ForEach(CaptionColorScheme.allCases) { scheme in
                                Text(scheme.shortLabel).tag(scheme)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(captionController.isBurning)
                        .accessibilityLabel("Caption colour scheme: Light Mode white background with black text, or Dark Mode black background with white text")

                        HStack(spacing: 8) {
                            Button {
                                Task {
                                    if let savedURL = captureController.lastSavedVideoURL {
                                        await captionController.generateCaptions(for: savedURL, using: aiKeyManager)
                                    } else {
                                        await captionController.pickMP4AndGenerateCaptions(using: aiKeyManager)
                                    }
                                }
                            } label: {
                                Label(
                                    captionController.isGenerating ? "Generating…" : (captureController.lastSavedVideoURL == nil ? "Caption MP4…" : "Caption Last Short"),
                                    systemImage: "captions.bubble"
                                )
                                .frame(maxWidth: .infinity, minHeight: 26)
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(captionController.isGenerating || captionController.isBurning || captureController.isRecording)

                            if captionController.result != nil {
                                Button {
                                    captionController.exportSRT()
                                } label: {
                                    Label(".srt", systemImage: "square.and.arrow.up")
                                        .frame(minHeight: 26)
                                }
                                .buttonStyle(.bordered)
                                .disabled(captionController.isBurning)
                                .accessibilityLabel("Export SRT subtitles")
                            }
                        }

                        if captionController.result != nil {
                            Button {
                                Task {
                                    await captionController.burnCaptionsAndPromptSave(
                                        fallbackVideoURL: captureController.lastSavedVideoURL
                                    )
                                }
                            } label: {
                                Label(
                                    captionController.isBurning ? "Burning Captions into MP4…" : "Burn Captions & Save MP4…",
                                    systemImage: "sparkles.tv"
                                )
                                .frame(maxWidth: .infinity, minHeight: 28)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.indigo)
                            .disabled(captionController.isBurning || captionController.isGenerating || captureController.isRecording)
                            .accessibilityHint("Burns 4-rounded-corner captions in the selected Light or Dark colour scheme onto your 9 by 16 MP4")
                        }

                        Text(captionController.statusMessage)
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        if let captionError = captionController.errorMessage {
                            Text(captionError)
                                .font(.caption)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let captionResult = captionController.result {
                            VStack(alignment: .leading, spacing: 4) {
                                ForEach(captionResult.attemptLogs) { log in
                                    Text("#\(log.priorityIndex) \(log.providerName) (\(log.tierName)): \(log.message)")
                                        .font(.caption2)
                                        .foregroundStyle(log.succeeded ? Color.green : Color.orange)
                                }

                                ScrollView {
                                    VStack(alignment: .leading, spacing: 4) {
                                        ForEach(captionResult.segments) { seg in
                                            Text("[\(SRTFormatter.formatTimestamp(seg.startSeconds))] \(seg.text)")
                                                .font(.caption)
                                                .textSelection(.enabled)
                                                .frame(maxWidth: .infinity, alignment: .leading)
                                        }
                                    }
                                }
                                .frame(maxHeight: 110)
                                .padding(8)
                                .background(Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }

                    Divider()

                    // AI API Keys, Library Search, Appearance & Privacy Quick Actions
                    VStack(alignment: .leading, spacing: 8) {
                        Button {
                            isShowingLibrarySearchSheet = true
                        } label: {
                            Label(
                                "Search Local Shorts (\(libraryStore.items.count))",
                                systemImage: "magnifyingglass"
                            )
                            .frame(maxWidth: .infinity, minHeight: 26)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityHint("Opens Boolean and operator search for your locally recorded Shorts and captions")

                        Button {
                            isShowingAIKeysSheet = true
                        } label: {
                            Label(
                                "AI API Keys (\(aiKeyManager.orderedEligibleEntries().count) ready / \(aiKeyManager.entries.count) total)",
                                systemImage: "key.fill"
                            )
                            .frame(maxWidth: .infinity, minHeight: 26)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityHint("Opens the ordered Keychain AI API key manager and consent controls")

                        HStack {
                            Button {
                                themeManager.toggleLightDarkMode()
                            } label: {
                                Label(themeManager.preference == .dark ? "Light Mode" : "Dark Mode", systemImage: "circle.lefthalf.filled")
                                    .frame(minHeight: 24)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                selectedHelpTopic = .privacyAndSecurity
                            } label: {
                                Label("Privacy", systemImage: "lock.shield")
                                    .frame(minHeight: 24)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
                .padding(.trailing, 4)
            }
            .frame(minWidth: 320, maxWidth: 380)
        }
        .padding(24)
        .frame(minWidth: 740, minHeight: 560)
        .task {
            await captureController.bootstrapCameraSession()
        }
        .onChange(of: captureController.settings.frameRate) { _, _ in
            captureController.reapplyFrameRate()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            captureController.teardownOnTermination()
        }
        .sheet(isPresented: $isShowingNetworkCamerasSheet) {
            NetworkCamerasView(store: networkCameraStore)
                .preferredColorScheme(themeManager.preference.colorScheme)
        }
        .onChange(of: captureController.lastSavedVideoURL) { _, newURL in
            if let url = newURL {
                libraryStore.recordSavedShort(
                    fileName: url.lastPathComponent,
                    settings: captureController.settings
                )
            }
        }
        .onChange(of: captionController.result) { _, newResult in
            if let result = newResult,
               let sourceURL = captionController.lastSourceVideoURL ?? captureController.lastSavedVideoURL {
                libraryStore.updateCaptions(
                    forFileName: sourceURL.lastPathComponent,
                    languageCode: captionController.selectedLanguage.rawValue,
                    captionTheme: captionController.selectedColorScheme,
                    segments: result.segments
                )
            }
        }
    }
}

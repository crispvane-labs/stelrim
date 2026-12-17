import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var themeManager: AppThemeManager
    @ObservedObject var aiKeyManager: AIKeyChainManager
    @ObservedObject var captureController: VerticalCaptureController
    @ObservedObject var shortcutManager: ShortcutKeyManager
    @Binding var selectedHelpTopic: HelpTopic?
    @Binding var isShowingAIKeysSheet: Bool

    @StateObject private var captionController = CaptionGenerationController()
    @StateObject private var networkCameraStore = NetworkCameraStore()
    @State private var isShowingNetworkCamerasSheet = false
    @State private var isHoveringCaptionBox = false
    @State private var dragStartPosition: CaptionNormalizedPosition?
    @State private var previewWidth: CGFloat = 280
    @State private var cameraPickerWidth: CGFloat = 180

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
        HStack(alignment: .top, spacing: 24) {
            // MARK: - Left Column: Live 9:16 Camera Feed + Recording Action Bar Below
            VStack(spacing: 12) {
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

                    // Draggable 4-Rounded-Corner Caption Box with Hover Red Cross (x) to Hide
                    if captionController.captionsEnabled {
                        GeometryReader { geo in
                            let trimmedCustom = captionController.customCaptionText.trimmingCharacters(in: .whitespacesAndNewlines)
                            let previewText = trimmedCustom.isEmpty
                                ? (captionController.result?.segments.first?.text ?? "Rounded Shorts caption preview")
                                : trimmedCustom
                            let posX = geo.size.width * CGFloat(captionController.captionPosition.x)
                            let posY = geo.size.height * CGFloat(captionController.captionPosition.y)

                            ZStack(alignment: .topTrailing) {
                                Text(previewText)
                                    .font(
                                        .system(
                                            size: max(8, geo.size.width * 0.044 * CaptionFontSizeSpec.scaleMultiplier(for: captionController.resolvedFontSizePoints)),
                                            weight: .bold,
                                            design: captionController.selectedFontStyle.swiftUIDesign
                                        )
                                    )
                                    .multilineTextAlignment(.center)
                                    .lineLimit(3)
                                    .foregroundStyle(captionController.selectedColorScheme.swiftUIForeground)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .fill(captionController.selectedColorScheme.swiftUIBackground)
                                            .shadow(color: Color.black.opacity(0.25), radius: 4, y: 2)
                                    )
                                    .frame(maxWidth: geo.size.width * 0.82)

                                if isHoveringCaptionBox {
                                    Button {
                                        isHoveringCaptionBox = false
                                        captionController.captionsEnabled = false
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 16, weight: .bold))
                                            .foregroundStyle(.white, .red)
                                            .shadow(radius: 2)
                                    }
                                    .buttonStyle(.plain)
                                    .offset(x: 7, y: -7)
                                    .help("Hide captions and turn off Captions setting")
                                    .accessibilityLabel("Hide caption box")
                                }
                            }
                            .position(x: posX, y: posY)
                            .onHover { hovering in
                                isHoveringCaptionBox = hovering
                            }
                            .gesture(
                                DragGesture(coordinateSpace: .local)
                                    .onChanged { value in
                                        let base = dragStartPosition ?? captionController.captionPosition
                                        if dragStartPosition == nil {
                                            dragStartPosition = base
                                        }
                                        let newX = Double(base.x) + Double(value.translation.width / max(1, geo.size.width))
                                        let newY = Double(base.y) + Double(value.translation.height / max(1, geo.size.height))
                                        captionController.captionPosition = CaptionNormalizedPosition(x: newX, y: newY)
                                    }
                                    .onEnded { _ in
                                        dragStartPosition = nil
                                    }
                            )
                            .accessibilityLabel("Draggable caption preview box")
                            .accessibilityHint("Drag to move captions anywhere on screen, or hover and click the red cross to hide captions")
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }

                    // Live Recording / Paused Badge & Timer
                    if captureController.isRecording {
                        VStack {
                            HStack(spacing: 6) {
                                Circle()
                                    .fill(captureController.isPaused ? Color.orange : Color.red)
                                    .frame(width: 10, height: 10)
                                Text(captureController.isPaused ? "PAUSED • \(formattedElapsed)" : "\(formattedElapsed) / 03:00")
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
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.width
                } action: { newWidth in
                    if newWidth > 0 {
                        previewWidth = newWidth
                    }
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .strokeBorder(
                            captureController.isRecording ? (captureController.isPaused ? Color.orange : Color.red) : Color.secondary.opacity(0.35),
                            lineWidth: captureController.isRecording ? 2.5 : 1
                        )
                )
                .accessibilityElement(children: .contain)
                .accessibilityLabel("9 by 16 vertical video preview stage")

                // Recording Action Controls Positioned Directly Below Left Live Camera Feed
                if captureController.isRecording {
                    HStack(spacing: 10) {
                        // Button 1: Pause / Resume (White background, Black text)
                        Button {
                            captureController.togglePauseRecording()
                        } label: {
                            Label(
                                captureController.isPaused ? "Resume" : "Pause",
                                systemImage: captureController.isPaused ? "play.fill" : "pause.fill"
                            )
                            .font(.headline)
                            .foregroundStyle(Color.black)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(Color.white, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .strokeBorder(Color.black.opacity(0.25), lineWidth: 1)
                            )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(captureController.isPaused ? "Resume recording" : "Pause recording")

                        // Button 2: Stop (Black background, White text)
                        Button {
                            Task {
                                await captureController.stopRecordingAndSave()
                            }
                        } label: {
                            Label("Stop", systemImage: "stop.fill")
                                .font(.headline)
                                .foregroundStyle(Color.white)
                                .frame(maxWidth: .infinity, minHeight: 38)
                                .background(Color.black, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Stop and save recording")
                    }
                    .frame(width: previewWidth)

                    Text(durationStatus.statusLabel)
                        .font(.caption.bold())
                        .foregroundStyle(durationStatus == .exceedsShortsLimit ? .orange : .secondary)
                        .frame(width: previewWidth)
                } else {
                    Button {
                        captureController.startRecording()
                    } label: {
                        Label("Start 9:16 Recording", systemImage: "record.circle")
                            .font(.headline)
                            .foregroundStyle(Color.white)
                            .frame(maxWidth: .infinity, minHeight: 38)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color(red: 0.86, green: 0.27, blue: 0.27))
                            )
                    }
                    .buttonStyle(.plain)
                    .frame(width: previewWidth)
                    .disabled(captureController.discoveryService.authorizationState != .authorized || captureController.discoveryService.cameras.isEmpty)
                    .opacity((captureController.discoveryService.authorizationState != .authorized || captureController.discoveryService.cameras.isEmpty) ? 0.5 : 1.0)
                    .accessibilityHint("Starts recording a 9 by 16 vertical MP4 video locally")
                }

                VStack(spacing: 4) {
                    Text(captureController.statusMessage)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.center)

                    if let error = captureController.errorMessage {
                        Text(error)
                            .font(.caption)
                            .foregroundStyle(.red)
                            .multilineTextAlignment(.center)
                    }
                }
                .frame(width: previewWidth)
            }
            .frame(minWidth: 280, maxWidth: 340)

            // MARK: - Right Column: Always-Visible Scrollbar Settings & Controls Sidebar
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Stelrim")
                        .font(.largeTitle.bold())

                    Divider()

                    // Camera Source
                    VStack(alignment: .leading, spacing: 8) {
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
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                proxy.size.width
                            } action: { newWidth in
                                if newWidth > 0 {
                                    cameraPickerWidth = newWidth
                                }
                            }
                        }

                        Button {
                            isShowingNetworkCamerasSheet = true
                        } label: {
                            Label(
                                networkCameraStore.cameras.isEmpty ? "Add Network Camera…" : "Network Cameras (\(networkCameraStore.cameras.count))",
                                systemImage: "network"
                            )
                            .lineLimit(1)
                            .minimumScaleFactor(0.85)
                            .frame(maxWidth: .infinity, minHeight: 24)
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .frame(width: cameraPickerWidth)
                        .disabled(captureController.isRecording)
                    }

                    Divider()

                    // Microphone Source, Mic Mode, Mute & Captions Checkboxes
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Microphone Source")
                                .font(.headline)
                            Spacer()
                            Button {
                                captureController.microphoneDiscoveryService.refreshMicrophones()
                                captureController.refreshMicMode()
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

                            // Dynamic macOS Mic Mode readout (Voice Isolation / Standard / Wide Spectrum)
                            Label("Mic Mode: \(captureController.activeMicModeName)", systemImage: "waveform.and.mic")
                                .font(.caption.bold())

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

                        // Captions Toggle Checkbox Positioned Directly Below Mute Microphone
                        HStack(alignment: .center, spacing: 6) {
                            Toggle("Captions", isOn: $captionController.captionsEnabled)
                                .font(.callout)
                            Image(systemName: "info.circle")
                                .foregroundStyle(.secondary)
                                .help("Show draggable rounded captions on the video preview and include captions when burning MP4 exports. Hover over the caption box and click the red cross to hide it.")
                            Text("(Show/hide draggable captions)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Divider()

                    // Save Folder Selector (Default: Documents/Stelrim; supports iCloud, Google Drive, Dropbox, OneDrive)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Save Recordings Folder")
                            .font(.headline)

                        HStack(spacing: 8) {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(Color.accentColor)
                            Text(captureController.saveDestinationManager.displayFolderName)
                                .font(.callout)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Button("Choose Folder…") {
                                captureController.saveDestinationManager.chooseSaveFolder()
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                            .disabled(captureController.isRecording)
                        }

                        if let lastURL = captureController.lastSavedVideoURL {
                            Button("Reveal Last Video in Finder") {
                                captureController.saveDestinationManager.revealInFinder(lastURL)
                            }
                            .buttonStyle(.borderless)
                            .font(.caption)
                        }

                        if let saveError = captureController.saveDestinationManager.lastErrorMessage {
                            Text(saveError)
                                .font(.caption)
                                .foregroundStyle(.red)
                        }
                    }

                    Divider()

                    // Output Format (9:16 MP4)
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

                    // AI Captions (Audio-Only) & BYOK Key Manager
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

                        Picker("Caption Font Style", selection: $captionController.selectedFontStyle) {
                            ForEach(CaptionFontStyle.allCases) { style in
                                Text(style.displayName).tag(style)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(captionController.isBurning)

                        HStack(spacing: 8) {
                            Text("Caption Font Size")
                                .font(.callout)
                            Spacer()
                            TextField("18", text: $captionController.captionFontSizeText)
                                .textFieldStyle(.roundedBorder)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 72)
                                .disabled(captionController.isBurning)
                                .accessibilityLabel("Caption Font Size")
                            Text("pt")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        TextField("Enter Captions...", text: $captionController.customCaptionText, axis: .vertical)
                            .textFieldStyle(.roundedBorder)
                            .lineLimit(2...4)
                            .accessibilityLabel("Enter Captions")

                        if captionController.result != nil {
                            Button {
                                captionController.exportSRT()
                            } label: {
                                Label("Export .srt", systemImage: "square.and.arrow.up")
                                    .frame(maxWidth: .infinity, minHeight: 26)
                            }
                            .buttonStyle(.bordered)
                            .disabled(captionController.isBurning)
                            .accessibilityLabel("Export SRT subtitles")
                        }

                        if captionController.result != nil && captionController.captionsEnabled {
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
                        }

                        Button {
                            isShowingAIKeysSheet = true
                        } label: {
                            Label(
                                "AI API Keys For Accurate Captions (\(aiKeyManager.orderedEligibleEntries().count) ready / \(aiKeyManager.entries.count) total)",
                                systemImage: "key.fill"
                            )
                            .frame(maxWidth: .infinity, minHeight: 26)
                        }
                        .buttonStyle(.bordered)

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
                }
                .padding(.trailing, 14)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.visible)
            .frame(minWidth: 360, maxWidth: 420)
        }
        .padding(24)
        .frame(minWidth: 760, minHeight: 620)
        .task {
            registerWorkspaceShortcuts()
            await captureController.bootstrapCameraSession()
        }
        .onChange(of: captureController.settings.frameRate) { _, _ in
            captureController.reapplyFrameRate()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            captureController.refreshMicMode()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            captureController.teardownOnTermination()
        }
        .sheet(isPresented: $isShowingNetworkCamerasSheet) {
            NetworkCamerasView(store: networkCameraStore)
                .preferredColorScheme(themeManager.preference.colorScheme)
        }
    }

    private func registerWorkspaceShortcuts() {
        shortcutManager.registerHandler(for: .startRecording) {
            if !captureController.isRecording {
                captureController.startRecording()
            }
        }
        shortcutManager.registerHandler(for: .pauseResumeRecording) {
            if captureController.isRecording {
                captureController.togglePauseRecording()
            }
        }
        shortcutManager.registerHandler(for: .stopRecording) {
            if captureController.isRecording {
                Task {
                    await captureController.stopRecordingAndSave()
                }
            }
        }
        shortcutManager.registerHandler(for: .toggleCaptions) {
            captionController.captionsEnabled.toggle()
        }
        shortcutManager.registerHandler(for: .toggleMuteMicrophone) {
            if !captureController.isRecording {
                captureController.audioSettings.isMuted.toggle()
            }
        }
        shortcutManager.registerHandler(for: .toggleSafeZoneGuide) {
            captureController.showSafeZoneGuides.toggle()
        }
        shortcutManager.registerHandler(for: .chooseSaveFolder) {
            if !captureController.isRecording {
                captureController.saveDestinationManager.chooseSaveFolder()
            }
        }
        shortcutManager.registerHandler(for: .manageNetworkCameras) {
            if !captureController.isRecording {
                isShowingNetworkCamerasSheet = true
            }
        }
        shortcutManager.registerHandler(for: .refreshDevices) {
            if !captureController.isRecording {
                captureController.discoveryService.refreshCameras()
                captureController.microphoneDiscoveryService.refreshMicrophones()
                captureController.refreshMicMode()
            }
        }
    }
}

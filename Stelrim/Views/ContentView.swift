import AppKit
import SwiftUI

struct ContentView: View {
    @ObservedObject var themeManager: AppThemeManager
    @ObservedObject var captureController: VerticalCaptureController
    @ObservedObject var shortcutManager: ShortcutKeyManager
    let uiZoomScale: CGFloat
    @Binding var selectedHelpTopic: HelpTopic?

    @State private var previewWidth: CGFloat = 280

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
                    if captureController.discoveryService.authorizationState == .authorized {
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
                                    .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                                }
                            )
                    }

                    // YouTube Shorts Mobile UI Danger Zones (Blur Zones with Thick Red Outline)
                    // Dynamically calibrated to Pixel 11 Pro XL / Android & iPhone YouTube Shorts overlay chrome.
                    if captureController.showSafeZoneGuides {
                        GeometryReader { geo in
                            let dangerZones = ShortsDeadZoneLayout(stageSize: geo.size)
                            let bottomRect = dangerZones.bottomDeadZoneRect
                            let rightRect = dangerZones.rightDeadZoneRect

                            ZStack(alignment: .topLeading) {
                                // Bottom UI Danger Zone (Profile Name row, Share your video button, Mobile Nav)
                                Rectangle()
                                    .fill(.ultraThinMaterial)
                                    .overlay(Color.black.opacity(0.28))
                                    .overlay(
                                        Rectangle()
                                            .strokeBorder(Color.red, lineWidth: 2.5)
                                    )
                                    .overlay {
                                        VStack(spacing: 6) {
                                            Text("YouTube Shorts UI Danger Zone")
                                                .font(.system(size: max(16, bottomRect.width * 0.068), weight: .bold))
                                                .multilineTextAlignment(.center)
                                                .minimumScaleFactor(0.5)
                                                .foregroundStyle(.white)
                                            Text("Profile Name • Share Button • Mobile Nav")
                                                .font(.system(size: max(12, bottomRect.width * 0.048), weight: .semibold))
                                                .multilineTextAlignment(.center)
                                                .minimumScaleFactor(0.5)
                                                .foregroundStyle(.white.opacity(0.92))
                                        }
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 8)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    }
                                    .frame(width: bottomRect.width, height: bottomRect.height)
                                    .position(x: bottomRect.midX, y: bottomRect.midY)

                                // Right UI Danger Zone (Like / Comment / Save / Share / Remix buttons)
                                Rectangle()
                                    .fill(.ultraThinMaterial)
                                    .overlay(Color.black.opacity(0.28))
                                    .overlay(
                                        Rectangle()
                                            .strokeBorder(Color.red, lineWidth: 2.5)
                                    )
                                    .overlay {
                                        VStack(spacing: 6) {
                                            Text("UI\nDanger\nZone")
                                                .font(.system(size: max(13, rightRect.width * 0.28), weight: .bold))
                                                .multilineTextAlignment(.center)
                                                .minimumScaleFactor(0.5)
                                                .foregroundStyle(.white)
                                            Text("Like\nSave\nShare")
                                                .font(.system(size: max(11, rightRect.width * 0.22), weight: .semibold))
                                                .multilineTextAlignment(.center)
                                                .minimumScaleFactor(0.5)
                                                .foregroundStyle(.white.opacity(0.92))
                                        }
                                        .padding(4)
                                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                                    }
                                    .frame(width: rightRect.width, height: rightRect.height)
                                    .position(x: rightRect.midX, y: rightRect.midY)
                            }
                            .allowsHitTesting(false)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }

                    // Visible 9:16 Reaction Overlay for macOS Thumbs Up / Thumbs Down
                    if let thumbsSymbol = captureController.activeThumbsReactionSymbol {
                        VStack {
                            HStack {
                                Text(thumbsSymbol)
                                    .font(.system(size: 52))
                                    .padding(12)
                                    .background(Color.black.opacity(0.45), in: Circle())
                                    .shadow(radius: 6)
                                    .transition(.scale.combined(with: .opacity))
                                Spacer()
                            }
                            .padding(.top, 44)
                            .padding(.leading, 16)
                            Spacer()
                        }
                        .allowsHitTesting(false)
                        .animation(.spring(response: 0.35, dampingFraction: 0.65), value: thumbsSymbol)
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
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(
                            captureController.isPaused
                                ? "Recording paused at \(formattedElapsed)"
                                : "Recording at \(formattedElapsed)"
                        )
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
                        // Button 1: Pause / Resume (White background, Black text, Black outline; Black+tick when paused)
                        Button {
                            captureController.togglePauseRecording()
                        } label: {
                            Label(
                                captureController.isPaused ? "Resume" : "Pause",
                                systemImage: captureController.isPaused ? "play.fill" : "pause.fill"
                            )
                            .font(.headline)
                        }
                        .buttonStyle(StelrimHighContrastButtonStyle(isSelected: captureController.isPaused, compact: false, fullWidth: true))
                        .accessibilityLabel(captureController.isPaused ? "Resume recording" : "Pause recording")

                        // Button 2: Stop (Black background, White text, White tick indicating active recording)
                        Button {
                            Task {
                                await captureController.stopRecordingAndSave()
                            }
                        } label: {
                            Label("Stop", systemImage: "stop.fill")
                                .font(.headline)
                        }
                        .buttonStyle(StelrimHighContrastButtonStyle(isSelected: true, compact: false, fullWidth: true))
                        .accessibilityLabel("Stop and save recording")
                    }
                    .frame(width: previewWidth)

                    Text(durationStatus.statusLabel)
                        .font(.caption.bold())
                        .foregroundStyle(durationStatus == .exceedsShortsLimit ? .orange : .secondary)
                        .frame(width: previewWidth)
                } else {
                    // Start 9:16 Recording (White background, Black text, Black outline)
                    Button {
                        captureController.startRecording()
                    } label: {
                        Label("Start 9:16 Recording", systemImage: "record.circle")
                            .font(.headline)
                    }
                    .buttonStyle(StelrimHighContrastButtonStyle(isSelected: false, compact: false, fullWidth: true))
                    .frame(width: previewWidth)
                    .disabled(captureController.discoveryService.authorizationState != .authorized || captureController.discoveryService.cameras.isEmpty)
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
                            StelrimDropdownMenu(
                                options: captureController.discoveryService.cameras.map {
                                    .init(id: $0.id, title: $0.localizedName)
                                },
                                selection: Binding(
                                    get: { captureController.selectedCameraID ?? captureController.discoveryService.cameras.first?.id ?? "" },
                                    set: { captureController.selectCamera($0) }
                                )
                            )
                            .disabled(captureController.isRecording)
                        }
                    }

                    Divider()

                    // Microphone Source, Mic Mode & Mute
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
                                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                            }
                        } else if captureController.microphoneDiscoveryService.microphones.isEmpty {
                            Text("No microphones detected")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        } else {
                            StelrimDropdownMenu(
                                options: captureController.microphoneDiscoveryService.microphones.map {
                                    .init(id: $0.id, title: $0.localizedName)
                                },
                                selection: Binding(
                                    get: { captureController.selectedMicrophoneID ?? captureController.microphoneDiscoveryService.microphones.first?.id ?? "" },
                                    set: { captureController.selectMicrophone($0) }
                                )
                            )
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

                            StelrimSegmentedControl(
                                options: AudioChannelMode.allCases.map { .init(id: $0, title: $0.displayLabel) },
                                selection: $captureController.audioSettings.channelMode
                            )
                            .disabled(captureController.isRecording || captureController.audioSettings.isMuted)

                            Toggle("Mute Microphone (Record Video Only)", isOn: $captureController.audioSettings.isMuted)
                                .toggleStyle(StelrimCheckboxToggleStyle())
                                .font(.callout)
                                .disabled(captureController.isRecording)
                        }
                    }

                    Divider()

                    // Save Folder Selector (Default: Documents/Stelrim; supports iCloud, Google Drive, Dropbox, OneDrive)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Save Recordings Folder")
                            .font(.headline)

                        HStack(spacing: 8) {
                            Image(systemName: "folder.fill")
                                .foregroundStyle(.primary)
                            Text(captureController.saveDestinationManager.displayFolderName)
                                .font(.callout)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer()
                            Button("Choose Folder…") {
                                captureController.saveDestinationManager.chooseSaveFolder()
                            }
                            .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                            .disabled(captureController.isRecording)
                        }

                        if let lastURL = captureController.lastSavedVideoURL {
                            Button("Reveal Last Video in Finder") {
                                captureController.saveDestinationManager.revealInFinder(lastURL)
                            }
                            .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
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

                        HStack(spacing: 8) {
                            Text("Resolution")
                                .font(.callout)
                            Spacer()
                            StelrimDropdownMenu(
                                options: VideoResolutionPreset.allCases.map { .init(id: $0, title: $0.displayLabel) },
                                selection: $captureController.settings.resolution
                            )
                            .disabled(captureController.isRecording)
                        }

                        HStack(spacing: 8) {
                            Text("Frame Rate")
                                .font(.callout)
                            Spacer()
                            StelrimSegmentedControl(
                                options: VideoFrameRate.allCases.map { .init(id: $0, title: $0.displayLabel) },
                                selection: $captureController.settings.frameRate
                            )
                            .frame(maxWidth: 220)
                            .disabled(captureController.isRecording)
                        }

                        HStack(spacing: 8) {
                            Text("Codec")
                                .font(.callout)
                            Spacer()
                            StelrimDropdownMenu(
                                options: VideoCodecOption.allCases.map { .init(id: $0, title: $0.displayLabel) },
                                selection: $captureController.settings.codec
                            )
                            .disabled(captureController.isRecording)
                        }

                        Toggle("Show Shorts Mobile Safe-Zone Guide", isOn: $captureController.showSafeZoneGuides)
                            .toggleStyle(StelrimCheckboxToggleStyle())
                            .font(.callout)
                    }
                }
                .padding(.trailing, 14)
                .padding(.bottom, 12)
            }
            .scrollIndicators(.visible)
            .frame(minWidth: 360, maxWidth: 420)
        }
        .scaleEffect(uiZoomScale)
        .padding(24)
        .frame(minWidth: 760, minHeight: 620)
        .task {
            registerWorkspaceShortcuts()
            await captureController.bootstrapCameraSession()
        }
        .onDisappear {
            // Window closed: release the camera/microphone unless a recording is running.
            captureController.suspendPreviewIfIdle()
        }
        .onChange(of: captureController.settings.frameRate) { _, _ in
            captureController.reapplyFrameRate()
        }
        .onChange(of: captureController.settings.resolution) { _, _ in
            captureController.reapplyFrameRate()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            captureController.refreshMicMode()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.willTerminateNotification)) { _ in
            captureController.teardownOnTermination()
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
        shortcutManager.registerHandler(for: .refreshDevices) {
            if !captureController.isRecording {
                captureController.discoveryService.refreshCameras()
                captureController.microphoneDiscoveryService.refreshMicrophones()
                captureController.refreshMicMode()
            }
        }
    }
}

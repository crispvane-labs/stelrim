import SwiftUI

struct PreferredSourcesSettingsView: View {
    @ObservedObject var captureController: VerticalCaptureController
    @ObservedObject var preferredSources: PreferredSourcePreferences
    @ObservedObject var cameraDiscovery: CameraDiscoveryService
    @ObservedObject var microphoneDiscovery: MicrophoneDiscoveryService
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    init(captureController: VerticalCaptureController) {
        self.captureController = captureController
        self.preferredSources = captureController.preferredSources
        self.cameraDiscovery = captureController.discoveryService
        self.microphoneDiscovery = captureController.microphoneDiscoveryService
    }

    private var cameraSelectionBinding: Binding<String> {
        Binding(
            get: { preferredSources.preferredCameraID ?? PreferredSourcePreferences.noPreferenceTag },
            set: { newValue in
                if newValue == PreferredSourcePreferences.noPreferenceTag {
                    preferredSources.setPreferredCamera(id: nil, name: nil)
                } else {
                    let matchedName = cameraDiscovery.cameras.first(where: { $0.id == newValue })?.localizedName
                        ?? preferredSources.preferredCameraName
                    preferredSources.setPreferredCamera(id: newValue, name: matchedName)
                }
            }
        )
    }

    private var microphoneSelectionBinding: Binding<String> {
        Binding(
            get: { preferredSources.preferredMicrophoneID ?? PreferredSourcePreferences.noPreferenceTag },
            set: { newValue in
                if newValue == PreferredSourcePreferences.noPreferenceTag {
                    preferredSources.setPreferredMicrophone(id: nil, name: nil)
                } else {
                    let matchedName = microphoneDiscovery.microphones.first(where: { $0.id == newValue })?.localizedName
                        ?? preferredSources.preferredMicrophoneName
                    preferredSources.setPreferredMicrophone(id: newValue, name: matchedName)
                }
            }
        )
    }

    private var savedCameraIsOffline: Bool {
        guard let prefID = preferredSources.preferredCameraID else { return false }
        return !cameraDiscovery.cameras.contains(where: { $0.id == prefID })
    }

    private var savedMicrophoneIsOffline: Bool {
        guard let prefID = preferredSources.preferredMicrophoneID else { return false }
        return !microphoneDiscovery.microphones.contains(where: { $0.id == prefID })
    }

    private var cameraDropdownOptions: [StelrimDropdownMenu<String>.Option] {
        var opts: [StelrimDropdownMenu<String>.Option] = [
            .init(id: PreferredSourcePreferences.noPreferenceTag, title: "No Preference")
        ]
        if savedCameraIsOffline, let offlineID = preferredSources.preferredCameraID {
            opts.append(.init(id: offlineID, title: "\(preferredSources.preferredCameraName ?? "Saved Camera") (Currently Disconnected)"))
        }
        opts.append(contentsOf: cameraDiscovery.cameras.map { .init(id: $0.id, title: $0.localizedName) })
        return opts
    }

    private var microphoneDropdownOptions: [StelrimDropdownMenu<String>.Option] {
        var opts: [StelrimDropdownMenu<String>.Option] = [
            .init(id: PreferredSourcePreferences.noPreferenceTag, title: "No Preference")
        ]
        if savedMicrophoneIsOffline, let offlineID = preferredSources.preferredMicrophoneID {
            opts.append(.init(id: offlineID, title: "\(preferredSources.preferredMicrophoneName ?? "Saved Microphone") (Currently Disconnected)"))
        }
        opts.append(contentsOf: microphoneDiscovery.microphones.map { .init(id: $0.id, title: $0.localizedName) })
        return opts
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Preferred Camera & Microphone")
                        .font(.title2.bold())
                    Text("Stelrim remembers your choices and automatically switches whenever your preferred device is connected and working in macOS.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer()
                Button("Done") {
                    dismiss()
                }
                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                .keyboardShortcut(.cancelAction)
            }

            Divider()

            // Preferred Camera Source
            VStack(alignment: .leading, spacing: 8) {
                Label("Preferred Camera Source", systemImage: "video.fill")
                    .font(.headline)

                StelrimDropdownMenu(
                    options: cameraDropdownOptions,
                    selection: cameraSelectionBinding,
                    fullWidth: true
                )
                .disabled(captureController.isRecording)

                cameraStatusLine
            }

            Divider()

            // Preferred Microphone Source
            VStack(alignment: .leading, spacing: 8) {
                Label("Preferred Microphone Source", systemImage: "mic.fill")
                    .font(.headline)

                StelrimDropdownMenu(
                    options: microphoneDropdownOptions,
                    selection: microphoneSelectionBinding,
                    fullWidth: true
                )
                .disabled(captureController.isRecording)

                microphoneStatusLine
            }

            if captureController.isRecording {
                Text("Recording in progress: preference changes are paused until recording stops.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }

            Spacer(minLength: 8)

            HStack {
                Button {
                    cameraDiscovery.refreshCameras()
                    microphoneDiscovery.refreshMicrophones()
                    captureController.applyPreferredCameraIfAvailable(forceConfigure: false)
                    captureController.applyPreferredMicrophoneIfAvailable(forceConfigure: false)
                } label: {
                    Label("Refresh Devices", systemImage: "arrow.clockwise")
                }
                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                .disabled(captureController.isRecording)

                Spacer()

                Button("Reset Both to No Preference") {
                    preferredSources.setPreferredCamera(id: nil, name: nil)
                    preferredSources.setPreferredMicrophone(id: nil, name: nil)
                }
                .buttonStyle(StelrimHighContrastButtonStyle(compact: true))
                .disabled(
                    captureController.isRecording
                    || (preferredSources.preferredCameraID == nil && preferredSources.preferredMicrophoneID == nil)
                )
            }
        }
        .padding(24)
        .frame(minWidth: 500, minHeight: 360)
    }

    @ViewBuilder
    private var cameraStatusLine: some View {
        if preferredSources.preferredCameraID == nil {
            Text("Status: No Preference — Stelrim keeps whichever camera you manually select.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if savedCameraIsOffline {
            Text("Status: Waiting — will auto-switch as soon as \(preferredSources.preferredCameraName ?? "your preferred camera") connects.")
                .font(.caption)
                .foregroundStyle(.orange)
        } else {
            Text("Status: Connected & active.")
                .font(.caption)
                .foregroundStyle(colorScheme == .light ? Color.black : Color.white)
        }
    }

    @ViewBuilder
    private var microphoneStatusLine: some View {
        if preferredSources.preferredMicrophoneID == nil {
            Text("Status: No Preference — Stelrim keeps whichever microphone you manually select.")
                .font(.caption)
                .foregroundStyle(.secondary)
        } else if savedMicrophoneIsOffline {
            Text("Status: Waiting — will auto-switch as soon as \(preferredSources.preferredMicrophoneName ?? "your preferred microphone") connects.")
                .font(.caption)
                .foregroundStyle(.orange)
        } else {
            Text("Status: Connected & active.")
                .font(.caption)
                .foregroundStyle(colorScheme == .light ? Color.black : Color.white)
        }
    }
}

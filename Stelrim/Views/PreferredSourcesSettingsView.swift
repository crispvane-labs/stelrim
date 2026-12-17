import SwiftUI

struct PreferredSourcesSettingsView: View {
    @ObservedObject var captureController: VerticalCaptureController
    @ObservedObject var preferredSources: PreferredSourcePreferences
    @ObservedObject var cameraDiscovery: CameraDiscoveryService
    @ObservedObject var microphoneDiscovery: MicrophoneDiscoveryService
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
                .keyboardShortcut(.cancelAction)
            }

            Divider()

            // Preferred Camera Source
            VStack(alignment: .leading, spacing: 8) {
                Label("Preferred Camera Source", systemImage: "video.fill")
                    .font(.headline)

                Picker("Preferred Camera Source", selection: cameraSelectionBinding) {
                    Text("No Preference")
                        .tag(PreferredSourcePreferences.noPreferenceTag)

                    if savedCameraIsOffline, let offlineID = preferredSources.preferredCameraID {
                        Text("\(preferredSources.preferredCameraName ?? "Saved Camera") (Currently Disconnected)")
                            .tag(offlineID)
                    }

                    ForEach(cameraDiscovery.cameras) { cam in
                        Text(cam.localizedName)
                            .tag(cam.id)
                    }
                }
                .labelsHidden()
                .disabled(captureController.isRecording)

                cameraStatusLine
            }

            Divider()

            // Preferred Microphone Source
            VStack(alignment: .leading, spacing: 8) {
                Label("Preferred Microphone Source", systemImage: "mic.fill")
                    .font(.headline)

                Picker("Preferred Microphone Source", selection: microphoneSelectionBinding) {
                    Text("No Preference")
                        .tag(PreferredSourcePreferences.noPreferenceTag)

                    if savedMicrophoneIsOffline, let offlineID = preferredSources.preferredMicrophoneID {
                        Text("\(preferredSources.preferredMicrophoneName ?? "Saved Microphone") (Currently Disconnected)")
                            .tag(offlineID)
                    }

                    ForEach(microphoneDiscovery.microphones) { mic in
                        Text(mic.localizedName)
                            .tag(mic.id)
                    }
                }
                .labelsHidden()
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
                .buttonStyle(.bordered)
                .disabled(captureController.isRecording)

                Spacer()

                Button("Reset Both to No Preference") {
                    preferredSources.setPreferredCamera(id: nil, name: nil)
                    preferredSources.setPreferredMicrophone(id: nil, name: nil)
                }
                .buttonStyle(.borderless)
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
                .foregroundStyle(.green)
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
                .foregroundStyle(.green)
        }
    }
}

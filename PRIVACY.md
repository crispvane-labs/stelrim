# Stelrim Privacy Policy

**Effective Date:** 18 December 2026  
**Version:** 1.0.0  
**Official URL:** `https://crispvanelabs.com/stelrim/privacy`

## 1. Zero-PII Local-First Architecture

Stelrim is designed from the ground up as a **100% offline, local-first, zero-PII** macOS application:

- **No Accounts or Login:** Stelrim does not require user registration, accounts, or sign-in.
- **No Cloud Uploads or Network Access:** Stelrim does not include the `com.apple.security.network.client` entitlement and makes **zero outbound network connections**.
- **No Analytics, Telemetry, or Tracking:** Stelrim contains no third-party analytics SDKs, crash-reporting trackers, advertising identifiers, or behavioral telemetry (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`).

## 2. Data Processed Locally on Your Mac

All media and preferences remain strictly on your Mac (or inside the local/cloud-synced folder you explicitly choose):

- **Camera & Microphone Streams:** Used solely to display the live 9:16 preview and record local MP4 video files while you actively run Stelrim.
- **Recorded Videos:** Saved directly to `Documents/Stelrim` (inside your app container by default) or to a folder you explicitly select via the macOS Open panel (e.g., iCloud Drive, Google Drive, Dropbox, or OneDrive). Stelrim never uploads files on your behalf; any cloud syncing is controlled solely by the folder provider you chose in macOS.
- **App Preferences & Disk-Space Preflight (`UserDefaults` `CA92.1`, `DiskSpace` `E174.1`):** `UserDefaults` stores your local recording settings (resolution, frame rate, codec, audio channels, mute state, safe-zone overlay toggle, preferred camera/microphone IDs, custom keyboard shortcuts, theme preference, and security-scoped bookmark data for your chosen save folder). Disk free-space is checked locally before starting a recording (`E174.1`) solely to ensure sufficient free storage to write your MP4 file.

## 3. Permissions & App Sandbox Entitlements

Stelrim runs inside the strict macOS **App Sandbox** with least-privilege entitlements:

- `com.apple.security.app-sandbox`: Enforces macOS sandbox isolation.
- `com.apple.security.device.camera`: Required for live 9:16 preview and video recording (`NSCameraUsageDescription`).
- `com.apple.security.device.audio-input`: Required for microphone audio recording (`NSMicrophoneUsageDescription`).
- `com.apple.security.files.user-selected.read-write`: Allows saving videos to folders you explicitly pick.
- `com.apple.security.files.bookmarks.app-scope`: Allows remembering your chosen save folder across app launches.

## 4. Regulatory & Legal Rights

Because Stelrim collects, stores, and transmits **zero personal information** to any developer server:

- **Australian Privacy Act 1988 (APPs):** No personal information is collected or disclosed by the developer, and no automated decision-making (APP 1.7–1.9) operates on user data.
- **GDPR / UK GDPR / CCPA / CPRA:** No personal data is collected, sold, or shared. You may delete all local recordings and preferences at any time directly on your Mac.
- **Children's Privacy (COPPA / Age Laws):** Stelrim does not collect personal data from users of any age.

## 5. Contact & Support

For privacy questions or support requests, visit `https://crispvanelabs.com/stelrim/support`.

# Stelrim — Mac App Store Readiness Kit (`1.0.0`)

**App Name:** `Stelrim`  
**Bundle Identifier:** `com.crispvanelabs.stelrim`  
**Marketing Version / Build:** `1.0.0 (1)`  
**Primary Category:** Video (`public.app-category.video`)  
**Distribution Target:** Mac App Store (Apple Silicon `arm64`, macOS 15.0+ Sequoia, built with Xcode 27 / macOS 27 SDK)

---

## 1. App Store Connect Listing Metadata (Guideline 2.3 Compliant)

- **Name (≤ 30 chars):** `Stelrim` *(7 chars)*
- **Subtitle (≤ 30 chars):** `9:16 Vertical Shorts Recorder` *(29 chars)*
- **Promotional Text (≤ 170 chars):** `Record crisp 9:16 vertical YouTube Shorts locally on your Mac with hardware MP4 encoding, UI Danger Zone guides, preferred device auto-switching, and zero cloud tracking.` *(169 chars)*
- **Keywords (≤ 100 chars):** `youtube,shorts,vertical,video,recorder,9:16,camera,webcam,mp4,hevc,creator,local,offline` *(88 chars)*
- **Privacy Policy URL (Staged for `crispvanelabs.com`):** `https://crispvanelabs.com/stelrim/privacy` *(must return HTTP 200 live before clicking Submit for Review)*
- **Support URL (Staged for `crispvanelabs.com`):** `https://crispvanelabs.com/stelrim/support` *(must return HTTP 200 live before clicking Submit for Review)*
- **Marketing / Docs URL (Optional):** `https://crispvanelabs.com/stelrim/docs`

### Description
Stelrim is a fast, 100% local-first macOS 9:16 vertical video recorder built specifically for YouTube Shorts creators.

**Key Features:**
- **Native 9:16 Vertical Preview & Danger Zones:** Frame your shot accurately with translucent `YouTube Shorts UI Danger Zone` overlays so your subject stays clear of mobile Like, Comment, Share, Profile Name, and navigation controls.
- **Hardware-Accelerated Fast Start MP4:** Default `1080 × 1920` (H.264 High Profile, 30 fps, Fast Start `moov`-first MP4, 48 kHz AAC-LC) plus `720p` low-bandwidth and `4K (2160 × 3840)` `30/60 fps` `H.264` / `HEVC` presets, with seamless `Pause` / `Resume` recording.
- **Flexible Camera & Microphone Switching:** Works with built-in MacBook cameras, iPhone Continuity Camera, USB/UVC webcams, virtual cameras, built-in mics, AirPods, and external USB/XLR microphones, with macOS Mic Mode (Voice Isolation) status and preferred device auto-switching.
- **Save Anywhere:** Defaults to `Documents/Stelrim`, or pick any local or cloud-synced folder (iCloud Drive, Google Drive, Dropbox, OneDrive) remembered securely across launches.
- **Customizable Keyboard Shortcuts & High-Contrast UI:** Assign your own Start, Pause/Resume, and Stop shortcuts (clean zero-shortcut defaults on first install) and switch between WCAG 2.2 AA monochrome Light and Dark modes.
- **100% Private & Offline:** No accounts, no analytics, no network access, and no cloud uploads.

---

## 2. App Privacy, Encryption & Compliance Declarations

- **App Privacy Nutrition Label:** **Data Not Collected** (`NSPrivacyTracking = false`, `NSPrivacyCollectedDataTypes = []`).
- **Required Reason API (`PrivacyInfo.xcprivacy`):** `NSPrivacyAccessedAPICategoryUserDefaults` → `CA92.1`.
- **Export Compliance:** `ITSAppUsesNonExemptEncryption = false` (no custom encryption; 100% offline).
- **App Sandbox Entitlements (Least Privilege — Guideline 2.4.5):**
  - `com.apple.security.app-sandbox = true`
  - `com.apple.security.device.camera = true`
  - `com.apple.security.device.audio-input = true`
  - `com.apple.security.files.user-selected.read-write = true`
  - `com.apple.security.files.bookmarks.app-scope = true`
  - `com.apple.security.network.client` **removed** (zero network requests).
- **Age Rating:** `4+` (no user-generated content sharing, no web browsing, no ads, no third-party AI).
- **EU DSA Trader Status:** Confirm your developer account Trader / Non-Trader declaration in App Store Connect before EU distribution.
- **Accessibility Nutrition Labels:** Supports High-Contrast Monochrome UI (Light & Dark), Keyboard Navigation, and VoiceOver labels.

---

## 3. Reviewer Notes & Screenshot Spec

- **Demo Account Required:** No (zero login/account flow).
- **Reviewer Test Steps:**
  1. Launch Stelrim and grant Camera & Microphone permissions when prompted.
  2. Observe the live 9:16 vertical camera preview and `YouTube Shorts UI Danger Zone` overlay.
  3. Click **Start 9:16 Recording**, optionally click **Pause** / **Resume**, then click **Stop** to save a Fast Start `.mp4` to `Documents/Stelrim` (or click **Choose Folder…** to pick another folder and verify it persists across relaunch).
  4. Close the main window (`⌘W`) and click the Stelrim Dock icon to confirm the window reopens cleanly (`applicationShouldHandleReopen`).
- **Mac App Store Screenshot Dimensions (Exact, No Alpha / 24-bit PNG or JPEG):**
  - `1280 × 800`, `1440 × 900`, `2560 × 1600`, or `2880 × 1800` (16:10 aspect ratio).

---

## 4. Mandatory Human-Only Submission Gate

- Per `apple-app-store-human-submit-only.md`, **final submission in App Store Connect (`Submit for Review` / `Add for Review`) must always be clicked manually by the human developer** after live `crispvanelabs.com/stelrim/{privacy,support}` URLs return HTTP `200` and TestFlight validation completes.

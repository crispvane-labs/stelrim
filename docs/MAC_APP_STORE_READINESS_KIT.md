# Stelrim — Mac App Store Readiness Kit

**App Name:** `Stelrim`  
**Bundle Identifier:** `com.crispvanelabs.stelrim`  
**Primary Category:** Video (`public.app-category.video`)  
**Target Platform:** macOS (`arm64` Apple Silicon native, App Sandbox enabled)  
**Baseline Date:** `2026-12-18`

---

## 1. App Store Connect Listing Metadata (Draft)

- **Subtitle (≤ 30 chars):** `9:16 Shorts Recorder & Captions` *(31 chars — trim to `9:16 Shorts Video & Captions` = 28 chars)*
- **Promotional Text (≤ 170 chars):** `Record crisp 9:16 vertical YouTube Shorts locally on Mac with your choice of camera, mic, and ordered Bring-Your-Own-Key multilingual AI captions.`
- **Keywords (≤ 100 chars):** `youtube shorts,vertical video,9:16 recorder,captions,subtitles,webcam,4k,mp4,byok,multilingual`
- **Public URLs (Must be verified live HTTP `200` on `crispvanelabs.com` before clicking Submit for Review):**
  - Privacy Policy URL: `https://crispvanelabs.com/stelrim/privacy` *(staged)*
  - Support URL: `https://crispvanelabs.com/stelrim/support` *(staged)*
  - Marketing / Docs URL: `https://crispvanelabs.com/stelrim/docs` *(staged)*

---

## 2. App Privacy & Compliance Declarations

- **App Privacy Nutrition Label:** **Data Not Collected** (Stelrim operates locally with zero publisher-operated servers, zero analytics, zero tracking, and zero account collection. User-supplied BYOK AI audio goes directly from the user's Mac to the user's chosen third-party AI provider only after explicit Guideline `5.1.2(i)` opt-in consent).
- **Export Compliance (`ITSAppUsesNonExemptEncryption`):** `NO` (`false` in `Info.plist`; uses only standard Apple OS HTTPS/TLS and macOS Keychain).
- **Age Rating Questionnaire (2026 Expanded Tiers):** `4+` (no UGC network, no social media feed, no chat, no gambling/loot boxes, no location sharing).
- **EU Digital Services Act (DSA):** Verify Trader / Non-Trader status in App Store Connect before EU distribution.
- **Accessibility Nutrition Labels (Verified):**
  - VoiceOver: Full labels & hints on camera/mic pickers, record button, VU meter, AI key reorder Up/Down buttons, and Boolean search chips.
  - Dark Interface & High Contrast: Native Light/Dark mode (`Settings → Switch Light/Dark modes`) + `21:1` WCAG AAA Light/Dark caption themes.
  - Sufficient Contrast & Reduced Transparency compatible.

---

## 3. Required Mac App Store Screenshots (Zero Alpha Channel)

Capture **16:10 landscape** macOS PNGs with **zero alpha transparency** and EXIF/PNG text chunks stripped (`1280×800`, `1440×900`, `2560×1600`, or `2880×1800` px):
1. Live 9:16 vertical recording workspace (Dark Mode) with camera/mic selectors and rounded caption preview pill.
2. Caption Light Mode vs. Caption Dark Mode safe-zone preview & multilingual transcript panel.
3. Ordered BYOK AI API Key Manager (`+`, `≡`, Delete) + Apple `5.1.2(i)` explicit consent modal.
4. Tockslip/Sheafmark Boolean Search sheet (`⌘F`) with quick-insert operator chips.
5. Light Mode full workspace & alphabetized menu bar (`Settings → Switch Light/Dark modes`).

---

## 4. Apple App Review Notes (Copy-Ready for App Store Connect)

```text
Thank you for reviewing Stelrim!

1. Zero-Account Local-First Workflow:
   - Stelrim requires no login or account. All 9:16 vertical MP4 recording, 48 kHz AAC audio mixing, rounded-corner caption burning, and Boolean library search run locally inside the macOS App Sandbox.

2. Testing Bring-Your-Own-Key (BYOK) AI Captions & Guideline 5.1.2(i) Consent:
   - Open Settings > Manage AI API Keys & Consent… (Shift+Cmd+K).
   - No pre-configured API key is required to test the full recording, audio mixing, Boolean search, or consent-gating flows.
   - To verify Guideline 5.1.2(i) compliance: click "+ Add API Key", enter any placeholder text, and observe that caption generation remains strictly blocked until the user clicks "Grant Consent", reviews the provider-specific disclosure naming the exact third-party AI service, and clicks "Accept & Enable". Consent can be revoked immediately via "Revoke All AI Consent" or by deleting the key row (which purges macOS Keychain via SecItemDelete).

3. Least-Privilege App Sandbox Entitlements (Guideline 2.4.5):
   - com.apple.security.device.camera: Live 9:16 camera preview and recording (MacBook camera, Continuity Camera, USB webcams).
   - com.apple.security.device.audio-input: Selectable microphone capture and live VU meter.
   - com.apple.security.files.user-selected.read-write: Saving exported MP4 and SRT files strictly via NSSavePanel/NSOpenPanel.
   - com.apple.security.network.client: Outbound HTTPS requests to user-consented AI transcription endpoints and local LAN HLS/RTSP camera bridges.

4. Window Reopen:
   - Closing the main window via the red X button reopens cleanly via clicking the Dock icon or Window > Show Main Window (Cmd+0).
```

---

## 5. Mandatory Human-Only Final Submission Gate

- Automation may archive and upload builds to App Store Connect / TestFlight (after Touch ID authorisation), but **the human developer must always review and manually click "Submit for Review" in App Store Connect**.

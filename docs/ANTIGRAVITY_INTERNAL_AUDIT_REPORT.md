# Stelrim — Historical Prototype Internal Audit (`v0.1.0` — Superseded)

> **Status: SUPERSEDED HISTORICAL PROVENANCE.** Retained strictly as an archive of the early `v0.1.0` prototype milestone (`0bf556c`). Modules mentioned below (`CaptionVideoBurner`, `NetworkCameraStore`, `AIKeyChainManager`) were intentionally removed prior to `1.0.0`. For the current `1.0.0` local-only recorder readiness and checklist, see `docs/MAC_APP_STORE_READINESS_KIT.md` and `docs/V1_0_RC_USER_GUIDE_AND_CHECKLIST.md`.

**Audit Date:** `2026-12-18`  
**Audited Baseline:** `v0.1.0-readiness` (`0bf556c`, `30/30` XCTest passing, `audit_project.py` = `0` errors / `0` warnings)  
**Scope:** OWASP MASVS / Microsoft SDL, Swift 6 concurrency, `AVFoundation` / `VideoToolbox` lifecycle, macOS Keychain & Guideline `5.1.2(i)` consent, App Sandbox (`2.4.5`), and WCAG 2.2 AA accessibility.

---

## Summary of Findings

- **CRITICAL:** `0`
- **HIGH:** `0`
- **MEDIUM:** `3` *(recommended to include in Phase 3 Step 9 3-way triage alongside Claude Code & Grok Build)*
- **LOW:** `2`

---

## Detailed Findings

### [MEDIUM-01] `VerticalCaptureController`: Re-configuring Frame Rate When User Changes `30 fps` ↔ `60 fps` After Launch
- **Location:** `Stelrim/Capture/VerticalCaptureController.swift` (`configureVideoInput(for:)`) and `Stelrim/Views/ContentView.swift` (`Picker("Frame Rate", ...)`).
- **Observation:** `configureVideoInput(for:)` applies `settings.frameRate` to the active `AVCaptureDevice` when a camera is first selected, but changing the `Frame Rate` segmented picker later updates `AVAssetWriter`'s expected frame rate without re-locking the `AVCaptureDevice` hardware frame duration.
- **Impact:** If the user switches from `30 fps` to `60 fps` without re-selecting the camera, the webcam may continue delivering `30 fps` frames into a `60 fps` writer profile.
- **Recommended Fix:** Add `.onChange(of: captureController.settings.frameRate)` (when `!isRecording`) to call `reapplyFrameRate()` on `captureQueue`.

### [MEDIUM-02] `VerticalCaptureController`: Recording Cleanup on Unexpected Window/App Termination
- **Location:** `Stelrim/Capture/VerticalCaptureController.swift` (`startRecording()` / `stopRecordingAndPromptSave()`).
- **Observation:** While temporary recording `.mp4` files live safely inside the App Sandbox `temporaryDirectory` (auto-purged by macOS), quitting Stelrim (`⌘Q`) mid-recording does not explicitly cancel `activeWriter` or stop `AVCaptureSession` cleanly in `applicationWillTerminate`.
- **Recommended Fix:** Hook `applicationWillTerminate` to stop `AVCaptureSession` and cancel/delete any unfinished temp recording file deterministically.

### [MEDIUM-03] `CaptionVideoBurner`: Live Preview Pill Always Displays Segment 1 While Idle
- **Location:** `Stelrim/Views/ContentView.swift` (Live 4-rounded-corner caption preview pill).
- **Observation:** The stage preview pill correctly demonstrates exact Caption Light/Dark styling and 4-rounded-corner safe-zone placement, showing `result?.segments.first?.text` when captions exist. Adding a small "Sample Preview" toggle or segment scrubber would let creators inspect longer multilingual lines before burning.
- **Recommended Fix:** Optional UX polish during Phase 3 Step 9 if external auditors agree.

### [LOW-01] `NetworkCameraStore`: Optional Keychain Split for RTSP/HLS Bridge Credentials
- **Location:** `Stelrim/NetworkCamera/NetworkCameraStore.swift` & `Stelrim/NetworkCamera/NetworkCameraModels.swift`.
- **Observation:** `sanitizedDisplayString` already redacts `user:pass@` from UI display and logs. However, if a user pastes `rtsp://user:pass@192.168.1.40/live`, the full URL string is currently saved in `UserDefaults` (`stelrim.network.cameras.v1`).
- **Recommended Fix:** Strip `user`/`password` before persisting the URL in `UserDefaults` and store optional bridge credentials strictly in macOS Keychain (`KeychainSecretStore`) during Phase 3 Step 9.

### [LOW-02] `AIKeyChainManager`: Explicit Keychain Access Group Readiness for Future Extensions
- **Location:** `Stelrim/AI/KeychainSecretStore.swift`.
- **Observation:** `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` and service `com.crispvanelabs.stelrim.ai-api-keys` are already strong and Mac App Store compliant. No action needed unless a companion `CMIOExtension` target is added in a future release.

---

## Verified Passed Controls (Zero Defects Found)
- **Apple Guideline `5.1.2(i)` (BYOK AI Consent):** Hard-gated; zero outbound requests possible before explicit per-provider opt-in; immediate revocation works.
- **Zero-PII & Secret Hygiene:** `0` PII/local-path/secret findings in source, assets, PNG chunks, and full Git history (`audit_project.py --strict`).
- **Mac App Store Hygiene:** `arm64` native, App Sandbox enabled, `PrivacyInfo.xcprivacy` bundled, Invisible Window Dock + `Window` menu reopen implemented, alphabetized menu bar (`Edit`, `File`, `Help`, `Settings`, `View`, `Window`), `About Stelrim` under `Stelrim`, `Settings` → `Switch Light/Dark modes`.

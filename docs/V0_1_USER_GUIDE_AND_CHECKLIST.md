# Stelrim — Historical Prototype User Guide & Checklist (`v0.1.0` — Superseded)

> **Status: SUPERSEDED HISTORICAL PROVENANCE.** This file records the early `v0.1.0` prototype milestone (`2026-12-17`). For the current `1.0.0` Release Candidate user guide and verification checklist, see `docs/V1_0_RC_USER_GUIDE_AND_CHECKLIST.md`.

**Build Version:** `0.1.0 (1)`  
**Target Platform & OS Version:** `macOS 27.2+` (Apple Silicon `arm64`, App Sandbox enabled)  
**Test Environment:** Local macOS + Brand-New Clean macOS User Account (Recommended Shoestring Stage 1)  
**Test Date:** `2026-12-17`

---

## Part A — Visual User Guide (Step-by-Step Workflows)

1. **First-Run Onboarding & Zero-PII Local State:**
   - Launch Stelrim. Expected: Opens directly into the 9:16 vertical recording workspace in `< 2s` with zero account wall, zero telemetry, and a single native macOS Camera permission prompt.
2. **Feature 1 — Live 9:16 Camera Preview & Vertical MP4 Recording:**
   - Choose a camera source (MacBook front camera, iPhone Continuity Camera, or USB webcam).
   - Select Resolution (`1080p` default, `720p` low-bandwidth, or `4K UHD`), Frame Rate (`30` or `60 fps`), and Codec (`H.264` universal default or `HEVC`).
   - Click **Start Recording**, observe the live Shorts timer (`≤ 60s` / `≤ 3:00`), click **Stop & Save**, and pick a save folder in the macOS Save dialog.
   - Expected: Output `.mp4` has exact `9:16` vertical dimensions (`1080 × 1920`, `720 × 1280`, or `2160 × 3840`), zero black bars, and Fast Start playback.
3. **Feature 2 — Selectable Microphone Input & 48 kHz Audio Mixing:**
   - Choose a microphone source (built-in laptop mic, wired/Bluetooth headphones, AirPods Pro 3, or USB/XLR microphone), confirm the live VU audio meter responds to speech, optionally toggle Mute or Stereo/Mono (`48 kHz` AAC-LC), and record a vertical MP4 clip.
   - Expected: Saved `.mp4` includes crisp `48 kHz` AAC audio in sync with video (zero drift) and mutes cleanly when toggled.
4. **Menu Bar, Appearance & Help:**
   - Verify top menu bar row alongside `Help` is sorted alphabetically (`Edit`, `File`, `Help`, `Settings`, `View`, `Window`), with `About Stelrim` under `Stelrim`.
   - Toggle `Settings` → `Switch Light/Dark modes` (`⇧⌘D`) and verify both modes render with crisp WCAG 2.2 AA contrast.

---

## Part B — Structured Tester Verification Checklist

### 1. Clean-Install, Sandbox & Window Reopen Integrity
- [x] **F1 (`v0.1.0-f1`, `2026-12-17`):** Verified PASS on local macOS (`10/10` XCTest, `0` audit findings).
- [ ] Installed and launched cleanly on a **brand-new clean macOS user account** with zero crashes or missing-cache errors.
- [ ] Activity Monitor confirms `Sandbox = Yes` for `Stelrim`.
- [ ] Closing the main window via the red `X` button allows clean reopening via **both** clicking the Dock icon and `Window` → `Show Main Window` (`⌘0`).

### 2. Feature 2 — Microphone & 48 kHz AAC Audio Verification
- [x] **F2 (`v0.1.0-f2`, `2026-12-17`):** Verified PASS on local macOS (`13/13` XCTest, `0` audit findings).
- [ ] Built-in mic, Bluetooth headphones / AirPods Pro 3, and external USB/XLR mics appear in **Microphone Source** and hot-plug cleanly.
- [ ] Live VU meter animates in real time when speaking and drops to zero when **Mute** is enabled.
- [ ] Recorded `.mp4` plays in QuickTime Player with `AAC, 48000 Hz` audio synced to lip movement.
- [ ] Denying macOS Microphone permission displays clear recovery guidance without blocking video preview/recording.

### 3. Feature 3 — Keychain Ordered Multi-Key AI Manager & Guideline 5.1.2(i) Consent Gate
- [x] **F3 (`v0.1.0-f3`, `2026-12-17`):** Verified PASS on local macOS (`15/15` XCTest, `0` audit findings).
- [ ] Clicking `+` adds a new AI API key textbox row (free or paid) with provider selector.
- [ ] Dragging the three-horizontal-line (`≡`) handle (or using keyboard Up/Down buttons) reorders keys top-to-bottom and persists order across app relaunch.
- [ ] Clicking a row's Delete button permanently removes the key from macOS Keychain and deletes the row from the UI.
- [ ] Explicit Apple Guideline 5.1.2(i) consent modal names the exact third-party AI provider before enabling transmission, and **Revoke All Consent** blocks transmission immediately.

### 4. Feature 4 — Multilingual Audio-Only AI Captioning & Waterfall Fallback
- [x] **F4 (`v0.1.0-f4`, `2026-12-18`):** Verified PASS on local macOS (`18/18` XCTest, `0` audit findings).
- [ ] Extracting audio from a recorded `.mp4` transmits only compressed `.m4a` narration (never video frames) and blocks if no consented key is configured.
- [ ] When key #1 fails (e.g., invalid/rate-limited `429`), Stelrim automatically falls back to key #2 and logs the provider switch with zero leaked API key characters.
- [ ] Multilingual captions (English, Mandarin, Korean, Japanese, Auto-Detect) display with clear EU AI Act Art. 50 `"AI-Generated Captions"` label and export cleanly to `.srt`.

### 5. Feature 5 — Rounded-Corner Light/Dark Safe-Zone Caption Burner onto `.mp4`
- [x] **F5 (`v0.1.0-f5`, `2026-12-18`):** Verified PASS on local macOS (`22/22` XCTest, `0` audit findings).
- [ ] Strictly two caption colour schemes are offered: **Caption Light Mode** (`#FFFFFF` background, `#000000` text) and **Caption Dark Mode** (`#000000` background, `#FFFFFF` text).
- [ ] Live preview and burned-in `.mp4` render all **4 rounded corners** positioned above the bottom `18%` YouTube Shorts overlay and clear of the right-edge mobile buttons.
- [ ] Burned-in `.mp4` plays cleanly in QuickTime Player with synchronized `48 kHz` AAC audio and multilingual captions across `720p`, `1080p`, and `4K`.

### 6. Feature 6 — Tockslip/Sheafmark Boolean Search for Local Recordings & Captions
- [x] **F6 (`v0.1.0-f6`, `2026-12-18`):** Verified PASS on local macOS (`26/26` XCTest, `0` audit findings).
- [ ] Saved and captioned Shorts automatically index locally (zero PII, zero API keys).
- [ ] Boolean queries (`AND`, `OR`, `NOT`, `(...)`, `"exact phrase"`, `-exclude`, `prefix*`) and qualifiers (`lang:`, `res:`, `fps:`, `date:`, `theme:`) filter recordings accurately.
- [ ] `Help` → `Insert Search Operator` opens the search bar with quick-insert operator chips ready.

### 7. Feature 7 — Local Network Camera (`rtsp://` / HLS) Input for Bridged Ring & IP Cameras
- [x] **F7 (`v0.1.0-f7`, `2026-12-18`):** Verified PASS on local macOS (`30/30` XCTest, `0` audit findings). Phase 2 MVP complete.
- [ ] Local LAN HLS (`.m3u8`) and `rtsp://`/`rtsps://` camera URLs can be added, selected, persisted, and deleted cleanly.
- [ ] Malformed, non-LAN cleartext `http://`, `file://`, and shell-injection URLs are rejected with clear error messages, and any embedded credentials are redacted from UI display.
- [ ] Switching back from a network camera to a native `AVFoundation` camera resumes live 9:16 preview cleanly.

### 2. Visual Layout, Responsiveness & WCAG 2.2 AA Accessibility
- [ ] Light Mode, Dark Mode, High Contrast, and Reduce Transparency render with legible contrast (`>= 4.5:1`).
- [ ] Full keyboard navigation (`Tab` / `Shift+Tab` / `Space` / `Return`) and VoiceOver announce every camera, preset, record, and help control (`>= 24×24 pt` targets).

### 3. Resilience, Offline & Failure Cases
- [ ] Denying macOS Camera permission displays clear recovery guidance with a button to open System Settings without crashing.
- [ ] Cancelling the Save dialog after stopping a recording cleanly discards the temporary file and resets the UI.
- [ ] Disconnecting an external webcam or Continuity Camera updates the camera list gracefully without freezing.
- [ ] App records and saves normally while completely offline (Airplane Mode / Wi-Fi off).

---

## Part C — Tester Sign-Off & Defect Log

| ID | Severity (`Blocker`/`High`/`Med`/`Low`) | Screen / Flow | Reproduction Steps | Expected vs. Actual | Disposition |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `T-01` | | | | | |

**Overall Verdict:** `[ ] PASS for Next Feature / Checkpoint` / `[ ] HOLD — Requires Fix`

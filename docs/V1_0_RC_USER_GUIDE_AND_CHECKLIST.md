# Stelrim `1.0.0` RC — User Guide & Verification Checklist

**Build Version:** `1.0.0 (1)`  
**Target Platform:** macOS 15.0+ (Apple Silicon `arm64`, App Sandbox enabled, Hardened Runtime enabled)

---

## 1. Quick-Start User Guide

1. **Launch & Permissions:** Open `Stelrim.app` and grant Camera and Microphone access when prompted by macOS.
2. **Select Camera & Microphone:** Pick your active camera and microphone on the right panel, or configure automatic switching in **Settings → Preferred Camera & Microphone…**.
3. **Configure Recording Preset:** Choose `720p`, `1080p` (default), or `4K`, `30 fps` or `60 fps`, `H.264` or `HEVC`, and `Stereo` or `Mono` audio.
4. **Choose Save Folder:** Videos save to `Stelrim App Container › Documents/Stelrim` inside Stelrim's sandbox container by default (open anytime via **Reveal Last Video in Finder**), or click **Choose Folder…** to save directly to any local or cloud-synced folder (`~/Movies`, `~/Documents`, iCloud Drive, Google Drive, Dropbox, OneDrive).
5. **Record, Pause & Stop:** Frame your shot inside the `YouTube Shorts UI Danger Zone` guide, click **Start 9:16 Recording**, use **Pause** / **Resume** as needed, and click **Stop** to finalize your Fast Start MP4.
6. **Optional Shortcuts & Theme:** Assign custom keyboard shortcuts in **Settings → Shortcut Keys…** and switch Light/Dark appearance via **Settings → Switch App Light/Dark modes**.

---

## 2. `1.0.0` RC Pre-Submission Verification Checklist

- [ ] **Automated Tests & Audit:** `xcodebuild test` passes 100% (`25/25` XCTests, zero Swift 6 strict concurrency warnings) and `audit_project.py --target github --strict` reports `0` errors / `0` warnings.
- [ ] **Least-Privilege App Sandbox:** `Stelrim.entitlements` has `app-sandbox`, `camera`, `audio-input`, `files.user-selected.read-write`, and `files.bookmarks.app-scope` — with `network.client` removed.
- [ ] **Persistent Custom Save Folder:** Selecting a custom folder, quitting (`⌘Q`), relaunching, and recording saves cleanly into the remembered folder without permission errors.
- [ ] **Invisible Window Reopen Test:** Closing the window (`⌘W`) and clicking the Dock icon reopens the main window cleanly.
- [ ] **Pause / Resume MP4 Integrity:** Recording → Pause → Resume → Stop produces a valid Fast Start `.mp4` with clean A/V sync in QuickTime Player.
- [ ] **Menu Bar & Help Hygiene:** Top-level menus are alphabetical (`Edit`, `File`, `Help`, `Settings`, `View`, `Window`), `About Stelrim` is under `Stelrim`, and `Help` opens cleanly without flashing or duplicating `Shortcut Keys`.
- [ ] **Shoestring Stage 1 Clean Account Test:** Verified on a fresh standard macOS user account (`docs/SHOESTRING_STAGE1_CLEAN_ACCOUNT_RUNBOOK.md`).
- [ ] **Live `crispvanelabs.com` URLs:** `https://crispvanelabs.com/stelrim/privacy` and `https://crispvanelabs.com/stelrim/support` return HTTP `200` before App Store Connect submission.

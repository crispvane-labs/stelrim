# Stelrim

Native macOS 9:16 vertical video recorder designed for YouTube Shorts, with hardware-accelerated Fast Start MP4 encoding, YouTube Shorts UI Danger Zone overlays, and a 100% local-first, zero-PII architecture.

## Highlights

- **Native 9:16 Vertical Capture:** Live 9:16 vertical preview with `YouTube Shorts UI Danger Zone` overlays (calibrated for mobile profile/share/nav and like/save/share columns) and native macOS Thumbs Up / Thumbs Down reaction rendering.
- **Global Hardware-Optimized MP4 Encoding:** Default `1080 × 1920` (H.264 High Profile, 30 fps, Fast Start `moov`-first MP4, 48 kHz AAC-LC) with optional `720p` low-bandwidth and `4K (2160 × 3840)` `30/60 fps` `H.264` / `HEVC` presets, plus seamless `Pause` / `Resume` recording.
- **Flexible Camera & Microphone Sources:** Built-in MacBook cameras, iPhone Continuity Camera, USB/UVC webcams, virtual cameras (`CMIOExtension`), built-in mics, wired/Bluetooth headphones, AirPods, external USB/XLR microphones, and macOS Mic Mode (Voice Isolation / Standard) support.
- **Preferred Device Auto-Switching:** Configure preferred camera and microphone sources (or `No Preference`) in **Settings → Preferred Camera & Microphone…** so Stelrim automatically switches when your preferred hardware connects.
- **Flexible Save Folder:** Defaults to `Stelrim App Container › Documents/Stelrim` (inside Stelrim's macOS App Sandbox container, instantly accessible via **Reveal Last Video in Finder**), with one-click selection of any local or cloud-synced folder (`~/Movies`, `~/Documents`, iCloud Drive, Google Drive, Dropbox, OneDrive) persisted via macOS App Sandbox security-scoped bookmarks and non-destructive fallback if an external/cloud drive is offline.
- **Customizable Keyboard Shortcuts:** Configure shortcuts for Start/Pause/Stop recording and menu actions in **Settings → Shortcut Keys…** (clean vanilla install starts with zero shortcuts assigned).
- **High-Contrast Monochrome UI:** WCAG 2.2 AA accessible controls across Light and Dark modes (`Settings → Switch App Light/Dark modes`).
- **100% Local-First & Zero-PII:** No accounts, no cloud uploads, no network entitlement, no analytics, and no telemetry.

## System Requirements

- macOS 15.0 (Sequoia) or later on Apple Silicon (`arm64`)
- Xcode 27+ (for building from source)

## Build & Test

```bash
xcodebuild -project Stelrim.xcodeproj -scheme Stelrim -configuration Debug test
```

## Documentation & Policies

- [Privacy Policy](PRIVACY.md) (`https://crispvanelabs.com/stelrim/privacy`)
- [Security & Vulnerability Disclosure](SECURITY.md)
- [Trademark Notice](TRADEMARK_NOTICE.md)
- [Third-Party Notices](THIRD_PARTY_NOTICES.md)
- [Support](docs/web/support.md) (`https://crispvanelabs.com/stelrim/support`)
- [User Guide](docs/web/docs.md) (`https://crispvanelabs.com/stelrim/docs`)

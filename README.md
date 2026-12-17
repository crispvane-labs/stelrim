# Stelrim

Native macOS 9:16 vertical video recorder designed for YouTube Shorts, with global hardware-optimized MP4 encoding and ordered Bring-Your-Own-Key (BYOK) multilingual AI captions.

## Core Capabilities

- **Native 9:16 Vertical Capture:** Default `1080 × 1920` (30 or 60 fps) progressive `.mp4` with Fast Start (`moov` atom at front), plus `720 × 1280` low-bandwidth and `2160 × 3840` (4K UHD) H.264 / HEVC (`hvc1`) presets.
- **Flexible Camera & Microphone Sources:** Built-in MacBook cameras, iPhone Continuity Camera, USB/UVC webcams, virtual cameras (`CMIOExtension`), compliant local RTSP (`rtsp://`) network streams, built-in mics, wired/Bluetooth headphones, AirPods, and external USB/XLR microphones.
- **Ordered Multi-Key AI Captioning (BYOK):** Add multiple free and paid AI API keys (`+`), reorder priority top-to-bottom (`≡`) for automatic waterfall fallback, and permanently delete any key from the UI and macOS Keychain.
- **High-Contrast Rounded Captions:** Bottom-positioned within YouTube Shorts mobile safe zones, four rounded corners, and two WCAG AAA colour schemes (Light: white background / black text; Dark: black background / white text).
- **Zero-PII Local-First Architecture:** No user accounts, analytics, ad tracking, or telemetry. Videos remain on your Mac; audio is sent to a user-selected third-party AI provider only after explicit opt-in consent.

## Build & Test (macOS / Apple Silicon)

```bash
xcodebuild -project Stelrim.xcodeproj -scheme Stelrim -destination 'platform=macOS' test
```

## Documentation & Governance

- Privacy Policy: [PRIVACY.md](./PRIVACY.md) *(planned public page: `crispvanelabs.com/stelrim/privacy`)*
- Security Policy: [SECURITY.md](./SECURITY.md)
- Trademark & Brand Notice: [TRADEMARK_NOTICE.md](./TRADEMARK_NOTICE.md)
- Third-Party Notices: [THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)
- Support: `crispvanelabs.com/stelrim/support` *(staged)*

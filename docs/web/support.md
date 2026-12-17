# Support & Security Contact — Stelrim

**Target Public URL (Staged):** `crispvanelabs.com/stelrim/support`

## Getting Help
- **In-App Guides:** Open **Help → Features and Usage guide** or **Help → Search Operator & Command Reference** inside Stelrim.
- **Documentation:** Visit `crispvanelabs.com/stelrim/docs` for setup guides covering cameras, microphones, AirPods, ordered BYOK AI API keys, and local network camera bridges.

## Common Troubleshooting
1. **Camera or Microphone Permission Denied:** Open macOS **System Settings → Privacy & Security → Camera** (and **Microphone**) and enable **Stelrim**.
2. **AI Captions Blocked (`No consented AI API keys are ready`):** Open **Settings → Manage AI API Keys & Consent…** (`⇧⌘K`), add a free or paid API key, and click **Grant Consent** for that provider.
3. **Amazon Ring / IP Cameras:** Ring does not expose a public local RTSP stream. Connect Ring cameras cleanly by running a local Homebridge or Scrypted bridge on your LAN and adding its local `.m3u8` HLS URL inside **Network / Ring Bridge Cameras…**.

## Coordinated Security Disclosure (EU CRA Art. 14)
Do **not** post security vulnerabilities publicly. Report vulnerabilities privately via the official Stelrim security advisory channel with your macOS version, Stelrim version, and minimal reproduction steps. Critical/actively exploited reports are acknowledged within **24 hours**; standard reports within **72 hours**.

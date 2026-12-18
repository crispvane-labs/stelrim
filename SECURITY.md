# Security Policy

## Supported Versions

| Version | Supported |
| :--- | :--- |
| `1.0.x` | Yes |

## Security Architecture

- **Strict macOS App Sandbox & Hardened Runtime:** Stelrim runs sandboxed with least-privilege entitlements (`camera`, `audio-input`, `files.user-selected.read-write`, `files.bookmarks.app-scope`) and **no network client entitlement**.
- **Zero Third-Party Dependencies:** Built exclusively with native Apple system frameworks (`SwiftUI`, `AppKit`, `AVFoundation`, `CoreMedia`, `CoreVideo`).
- **Zero-PII Local Storage:** No user accounts, no cloud endpoints, and no secrets stored on disk.

## Reporting a Vulnerability (EU CRA Article 14 Aligned)

Please do **not** open a public issue for security vulnerabilities.

1. Use **GitHub Private Vulnerability Reporting** (Security Advisories) on the official repository, or contact support via `https://crispvanelabs.com/stelrim/support`.
2. Include steps to reproduce, affected macOS version, Stelrim version, and impact assessment.
3. Never include personal data or credentials in vulnerability reports.

### Response Targets

- **Critical / Actively Exploited Vulnerabilities:** Acknowledgement within **24 hours**.
- **Standard Vulnerabilities:** Initial triage and response within **72 hours**.

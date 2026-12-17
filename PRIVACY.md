# Privacy Policy — Stelrim

**Effective Date:** 2026-12-17  
**Publisher:** Stelrim Contributors (`crispvanelabs.com`)

## 1. Zero-PII Local-First Architecture

Stelrim is engineered to operate locally on your Mac without collecting, storing, selling, or transmitting Personal Identifying Information (PII), user accounts, analytics, advertising identifiers, or telemetry.

## 2. Data Stored Locally on Your Mac

- **Recordings & Exports:** Video and audio recordings are written exclusively to locations you select on your Mac.
- **Appearance & App Preferences:** Local preferences (such as Light/Dark mode and recording preset choices) are stored in standard macOS `UserDefaults` inside the App Sandbox container.
- **User-Supplied AI API Keys (BYOK):** Any free or paid AI API keys you choose to add are stored strictly in your local **macOS Keychain** (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). Deleting a key row in Stelrim permanently deletes the secret from Keychain and clears it from memory.

## 3. Third-Party AI Captioning & Explicit Opt-In Consent (Apple Guideline 5.1.2(i))

- Stelrim does **not** send any video, audio, or text to any external AI service by default.
- If you enable AI caption generation with your own API key, Stelrim extracts **only the narration audio track** (never your full video) and transmits it directly from your Mac to the specific third-party AI provider you selected.
- Before any audio leaves your Mac, Stelrim presents an explicit in-app disclosure naming the exact third-party AI provider and requires your affirmative opt-in consent.
- You may revoke AI data-sharing consent or delete your API keys at any time inside **Settings**. Each third-party AI provider processes audio under the terms and privacy policy of your account with that provider.

## 4. Automated Decision-Making & AI Transparency (Australia APP 1.7–1.9 & EU AI Act Art. 50)

- **Australian Privacy Act 1988 (APP 1.7–1.9):** Stelrim does **not** use personal information in any computer program to make or substantially assist automated decisions affecting individual rights or interests.
- **EU AI Act Article 50:** Stelrim clearly labels AI-generated captions in the interface so users always know when captions were produced by an AI transcription model.

## 5. Legal Rights & Statutory Consumer Guarantees

- **GDPR / UK GDPR / CCPA-CPRA / Australian Privacy Principles:** Because Stelrim operates locally with zero publisher-operated servers or remote user profiles, no server-side personal profile exists to access, sell, or erase.
- **Australian Consumer Law (ACL):** Nothing in this policy excludes, restricts, or modifies any non-excludable consumer guarantee or statutory right under applicable law.

## 6. Contact & Updates

For privacy inquiries, use the official Stelrim Support page (`crispvanelabs.com/stelrim/support`) or the official Mac App Store support listing. Material updates will be published with an updated Effective Date.

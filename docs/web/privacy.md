# Privacy Policy — Stelrim

**Target Public URL (Staged):** `crispvanelabs.com/stelrim/privacy`  
**Effective Date:** `2026-12-18`  
**Publisher:** CrispVane Labs / Stelrim Contributors

## 1. Local-First, Zero-PII Design
Stelrim is a native macOS application designed to record 9:16 vertical videos locally on your Mac. Stelrim does **not** require a user account, does **not** run third-party analytics or advertising trackers, and does **not** collect or store Personal Identifying Information (PII) on publisher-operated servers.

## 2. Data Stored Strictly on Your Mac
- **Video & Audio Recordings:** Saved exclusively to folders you choose via macOS Save dialogs.
- **App Preferences & Local Search Index:** Stored inside your Mac's App Sandbox container (`UserDefaults`). You can clear your local Shorts search index at any time inside Stelrim.
- **User-Supplied AI API Keys (Bring Your Own Key):** Stored exclusively in **macOS Keychain** (`kSecAttrAccessibleWhenUnlockedThisDeviceOnly`). Deleting a key row in Stelrim permanently deletes the secret from macOS Keychain and clears it from memory.

## 3. Third-Party AI Captioning & Explicit Consent (Apple Guideline 5.1.2(i))
- Stelrim never transmits video, audio, or text to any external AI service by default.
- When you choose to generate AI captions with your own API key, Stelrim extracts **only the compressed narration audio track** (never your video frames) and sends it directly from your Mac to the specific third-party AI provider you configured (such as Google Gemini API, Groq Whisper API, OpenAI Whisper API, or a custom OpenAI-compatible endpoint).
- Before any audio leaves your Mac, Stelrim displays an explicit disclosure naming that exact third-party AI provider and requires your affirmative opt-in consent.
- You may revoke consent for any or all providers—or delete your API keys—at any time in **Settings → Manage AI API Keys & Consent…**.

## 4. Regulatory Disclosures (Australia, EU & International)
- **Australian Privacy Act 1988 (APP 1.7–1.9 Automated Decision-Making):** Stelrim does **not** use personal information in any computer program to make or substantially assist automated decisions affecting individual rights or interests.
- **Australian Consumer Law (ACL):** Nothing in this policy excludes, restricts, or modifies any non-excludable consumer guarantee or statutory right under applicable law.
- **EU AI Act Article 50:** AI-generated captions are explicitly labeled (`AI-Generated`) in Stelrim.
- **GDPR / UK GDPR / CCPA-CPRA:** Because Stelrim operates locally with zero publisher-operated servers, no remote personal profile exists to access, sell, or delete.

## 5. Contact
For privacy questions or security reports, visit `crispvanelabs.com/stelrim/support`.

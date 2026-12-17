# Stelrim — Release-Candidate User Guide & Structured Tester Checklist (`v1.0 RC`)

**Build Version:** `0.1.0 (1)` *(Target RC: `1.0.0`)*  
**Target Platform & OS Version:** `macOS 27.2+` (`arm64` Apple Silicon native, App Sandbox enabled)  
**Test Environment:** Clean macOS User Account / TestFlight for Mac / BetaTesting.com Private NDA  
**Baseline Date:** `2026-12-18`

---

## Part A — Visual User Guide (Step-by-Step Workflows)
*(Attach EXIF-stripped 16:10 native macOS PNG screenshots before exporting final PDF for external NDA testers.)*

1. **First-Run Onboarding & Zero-PII Local State:**
   - Launch `Stelrim.app`. Expected: Opens in `< 2s` with zero account wall, native macOS Camera & Microphone permission prompts, and a crisp 9:16 vertical viewfinder.
   - *Screenshot Placeholder:* `fig-01-onboarding-dark.png` *(16:10, no alpha, EXIF stripped)*
2. **Core Workflow 1 — 9:16 Vertical Recording & 48 kHz AAC Audio:**
   - Select Camera Source (MacBook front cam, Continuity Camera, USB webcam, or Network/Ring Bridge) and Microphone Source (built-in, headphones, AirPods Pro 3, USB/XLR).
   - Verify live VU audio meter, choose `1080p` (default), `720p` (low-bandwidth), or `4K UHD`, pick `30` or `60 fps` and `H.264` or `HEVC`, click **Start 9:16 Recording**, then **Stop & Save MP4**.
   - Expected: Fast Start `.mp4` with exact `9:16` vertical dimensions, zero black bars, and synced `48 kHz` AAC audio.
   - *Screenshot Placeholder:* `fig-02-recording-stage.png`
3. **Core Workflow 2 — Ordered BYOK AI API Keys & Guideline 5.1.2(i) Consent:**
   - Open `Settings` → **Manage AI API Keys & Consent…** (`⇧⌘K`).
   - Add multiple free/paid keys (`+`), reorder priority top-to-bottom (`≡` drag handle or Up/Down arrows), grant explicit provider consent naming the exact AI service, and test deleting a key row (purges macOS Keychain).
   - *Screenshot Placeholder:* `fig-03-byok-keys-consent.png`
4. **Core Workflow 3 — Multilingual Audio-Only Captions & Rounded Light/Dark Burn:**
   - Select language (Auto-Detect, English, Mandarin, Korean, Japanese, etc.), click **Caption Last Short**, toggle **Caption Light** (`#FFFFFF` bg / `#000000` text) or **Caption Dark** (`#000000` bg / `#FFFFFF` text), verify the 4-rounded-corner safe-zone preview pill, and click **Burn Captions & Save MP4…** (plus optional `.srt` export).
   - *Screenshot Placeholder:* `fig-04-captions-light-dark.png`
5. **Core Workflow 4 — Boolean Library Search (`⌘F`) & Menu Bar:**
   - Press `⌘F` (or `Help` → `Insert Search Operator`), test Boolean queries (`AND`, `OR`, `NOT`, `(...)`, `"phrase"`, `-exclude`, `prefix*`, `lang:`, `res:`, `fps:`, `theme:`), and verify `Settings` → `Switch Light/Dark modes` (`⇧⌘D`).
   - *Screenshot Placeholder:* `fig-05-boolean-search-light.png`

---

## Part B — Structured Tester Verification Checklist

### 1. Clean-Install, Sandbox & Window Reopen Integrity
- [ ] Installed cleanly on a **brand-new clean macOS user account** (or via **TestFlight for Mac**) with zero crashes or missing-cache errors.
- [ ] Activity Monitor confirms **`Sandbox = Yes`**; `Console.app` shows zero sandbox denial errors for `Stelrim`.
- [ ] Closing main window via red `X` reopens cleanly via **both** clicking the Dock icon and `Window` → `Show Main Window` (`⌘0`).
- [ ] Top menu bar row alongside `Help` is sorted alphabetically (`Edit`, `File`, `Help`, `Settings`, `View`, `Window`), with `About Stelrim` under `Stelrim` (omitted from `Help`).

### 2. Visual Layout, Responsiveness & WCAG 2.2 AA Accessibility
- [ ] Light Mode, Dark Mode, High Contrast, and Reduce Transparency render with legible contrast (`>= 4.5:1` UI; `21:1` caption pills).
- [ ] Full keyboard navigation (`Tab` / `Shift+Tab` / `Space` / `Return` / `Esc`) and VoiceOver announce every interactive control (`>= 24×24 pt` targets).

### 3. Resilience, Offline & Security Edge Cases
- [ ] Airplane Mode / Wi-Fi off: camera preview, recording, saving, local caption burning (when captions already generated), and Boolean search work cleanly; AI caption generation fails gracefully without leaking any API key.
- [ ] Malformed Boolean queries and invalid/non-LAN/shell-injection network camera URLs are rejected safely without crashes.
- [ ] Revoking AI consent immediately blocks outbound audio transmission; deleting a key removes it permanently from macOS Keychain and UI.

---

## Part C — Tester Sign-Off & Defect Log

| ID | Severity (`Blocker`/`High`/`Med`/`Low`) | Screen / Flow | Reproduction Steps | Expected vs. Actual | Vision-Aligned Disposition |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `RC-01` | | | | | |

**Overall Verdict:** `[ ] PASS for Mac App Store Submission` / `[ ] HOLD — Requires Fix & Automated RC Re-Audit`

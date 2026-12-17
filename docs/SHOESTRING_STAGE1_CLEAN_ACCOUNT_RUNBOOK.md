# Stelrim — Shoestring Stage 1 Clean macOS Account Pre-Flight Runbook ($0)

**Target Build:** `Stelrim.app` (`Release`, `arm64`, App Sandbox enabled)  
**Policy Alignment:** Recommended Shoestring Plan for macOS Apps (Stage 1 of 3 — Pre-Flight Check before TestFlight Beta and BetaTesting.com NDA audit)

---

## 1. Prepare a Brand-New Clean macOS User Account

1. Open **System Settings** → **Users & Groups** → **Add User…** and create a fresh Standard user account (e.g., `Stelrim Clean Test`).
2. Copy the compiled Release `Stelrim.app` into `/Applications/Stelrim.app` so the clean account can launch it without touching your main developer home directory.
3. Log into the clean macOS user account.

---

## 2. Mandatory Mac App Store Pre-Flight Checks

1. **First-Run Cold Launch & Zero-PII State:**
   - Launch `Stelrim.app`. Confirm it opens in `< 2s` with zero crash, zero account wall, and zero leftover preferences from your developer account.
2. **Activity Monitor Sandbox Verification:**
   - Open **Activity Monitor** → **View** → **Columns** → enable **Sandbox**.
   - Locate `Stelrim` and confirm **`Sandbox = Yes`**.
3. **`Console.app` Sandbox Denial Check:**
   - Open **Console.app**, filter by `process:Stelrim` and `deny`, and exercise every feature below. Confirm **zero** sandbox denial errors appear.
4. **The "Invisible Window" Reopen Test (MAS Rejection Trap):**
   - Close Stelrim's main window via the red `X` button.
   - Click the **Stelrim** Dock icon → confirm the main window reopens cleanly.
   - Close again via red `X`, then click **`Window` → `Show Main Window` (`⌘0`)** → confirm it reopens cleanly.
5. **Menu Bar & Appearance Check:**
   - Confirm top menu bar row alongside `Help` is sorted alphabetically: `Edit`, `File`, `Help`, `Settings`, `View`, `Window`, with `About Stelrim` under `Stelrim` (and omitted from `Help`).
   - Toggle `Settings` → `Switch Light/Dark modes` (`⇧⌘D`) and verify both modes + Reduce Transparency.
6. **End-to-End Core Flow on Clean Account:**
   - Grant Camera & Microphone prompts → record a 5-second `1080 × 1920` Short → save via Save dialog → verify `H.264` + `48 kHz AAC` playback in QuickTime Player.
   - Open `AI API Keys` (`⇧⌘K`) → add a key, reorder (`≡`), test `5.1.2(i)` consent modal (Decline then Accept), test Delete, and verify Revoke All Consent.
   - Generate AI captions (if online with key), burn both **Caption Light** and **Caption Dark** 4-rounded-corner `.mp4` exports, and test `⌘F` Boolean search + local Network Camera validation.
   - Turn Wi-Fi off (Airplane Mode) and confirm recording, saving, and Boolean search work 100% offline.

---

## 3. Next Stages After Stage 1 Passes

- **Stage 2 ($0):** Archive and upload to **TestFlight for Mac** → pass Apple Beta App Review → invite small volunteer Mac user wave.
- **Stage 3 (~$100–$200):** Run **5 Mac testers on BetaTesting.com** under private NDA via your TestFlight link for recorded UX walkthroughs and structured bug reports.

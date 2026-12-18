# Stelrim `1.0.0` — Shoestring Plan Stage 1 Clean macOS Account Runbook

**Cost:** `$0`  
**Target Build:** `Stelrim 1.0.0 (1)` Release, App Sandbox + Hardened Runtime enabled, `com.apple.security.network.client` removed, `com.apple.security.files.bookmarks.app-scope` enabled.

---

## Pre-Flight Setup

1. Create a fresh **Standard** macOS user account in **System Settings → Users & Groups** (e.g., `StelrimTest`) and log into it.
2. Launch `/Applications/Stelrim.app`.

---

## Numbered Manual Verification Checklist (Stage 1)

1. **Clean Launch & Hardware Prompts:** Confirm Stelrim opens cleanly with zero crash dialogs, prompts for **Camera** and **Microphone** permissions, and displays the live 9:16 vertical camera preview once approved.
2. **YouTube Shorts UI Danger Zones:** Confirm the translucent blurred bottom (`YouTube Shorts UI Danger Zone`) and right (`UI Danger Zone`) overlays appear with thick red borders and large readable text; toggle **Show Shorts Mobile Safe-Zone Guide** off and back on.
3. **Default `Documents/Stelrim` Save & Pause/Resume:** Click **Start 9:16 Recording**, wait 3 seconds, click **Pause**, wait 2 seconds, click **Resume**, wait 3 seconds, then click **Stop**. Confirm the saved `.mp4` plays cleanly with synced audio in QuickTime Player.
4. **App Sandbox Security-Scoped Bookmark Persistence (`files.bookmarks.app-scope`):** Click **Choose Folder…**, pick a custom folder (e.g., a folder on Desktop or iCloud Drive), quit Stelrim completely (`⌘Q`), relaunch Stelrim, record a 3-second clip, and confirm it saves directly into your remembered custom folder with zero permission errors.
5. **Invisible Window Reopen Test (Apple macOS Reviewer Check):** Press `⌘W` (or **File → Close Window**) to close the main window, then click the **Stelrim** icon in the macOS Dock. Confirm the main window reopens cleanly.
6. **Preferred Device Auto-Switching & Zero-Shortcut Vanilla Default:** Open **Settings → Preferred Camera & Microphone…** (confirm `No Preference` default) and **Settings → Shortcut Keys…** (confirm all actions start unassigned on a clean install).
7. **Monochrome High-Contrast Light & Dark Modes + Help Menu:** Toggle **Settings → Switch App Light/Dark modes** and verify monochrome button/checkbox contrast in both modes; open **Help** and confirm all 5 items appear alphabetically without flashing and without a duplicate `Shortcut Keys` entry.
8. **Offline / Denied Permission Edge Cases:** Turn Wi-Fi off (confirm 100% offline operation with zero errors) and verify graceful status feedback if Camera or Microphone permission is revoked in System Settings.

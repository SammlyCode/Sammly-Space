<p align="right">
  <a href="README.md">العربية</a> | <strong>English</strong>
</p>

<p align="center">
  <a href="https://sammly.com/"><img src="assets/AppIcon-1024.png" width="120" alt="Sammly Space app icon"></a>
</p>

<h1 align="center">Sammly Space</h1>

<p align="center"><strong>Know where your space goes.</strong></p>

<p align="center">
  A free, open-source, native macOS storage intelligence app built with Swift, SwiftUI, AppKit, and Swift Charts. Zero Electron, zero cloud calls, zero telemetry, and zero automatic file deletion.
</p>

<p align="center">
  <strong>Powered by Sammly Business Solutions — <a href="https://sammly.com">sammly.com</a></strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-0A84FF?style=flat-square&logo=apple&logoColor=white" alt="macOS 14+">
  <img src="https://img.shields.io/badge/Swift-SwiftUI%20%2B%20Charts-F05138?style=flat-square&logo=swift&logoColor=white" alt="SwiftUI">
  <img src="https://img.shields.io/badge/License-Apache--2.0-2EA44F?style=flat-square" alt="Apache-2.0">
  <img src="https://img.shields.io/badge/Privacy-100%25%20Local%20%26%20Private-16A34A?style=flat-square" alt="100% Local & Private">
</p>

---

## Direct Download (`v5.0.0`)

<p align="center">
  <a href="https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/Sammly-Space-5.0.0-macOS-Universal.dmg">
    <img src="https://img.shields.io/badge/⬇%20Direct%20Download%20for%20macOS-(Sammly%20Space%20v5.0.0%20Universal%20DMG)-0A84FF?style=for-the-badge&logo=apple&logoColor=white" alt="Direct Download Sammly Space">
  </a>
</p>

Download the latest stable release directly from [GitHub Release `v5.0.0`](https://github.com/SammlyCode/Sammly-Space/releases/tag/v5.0.0) (or the [latest release page](https://github.com/SammlyCode/Sammly-Space/releases/latest)):

| Platform | Package | Direct Download | SHA-256 |
| :--- | :--- | :--- | :--- |
| **macOS 14+** (Apple Silicon & Intel Universal) | Disk Image `.dmg` | [`Sammly-Space-5.0.0-macOS-Universal.dmg`](https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/Sammly-Space-5.0.0-macOS-Universal.dmg) | [`.sha256`](https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/Sammly-Space-5.0.0-macOS-Universal.dmg.sha256) · [`SHA256SUMS.txt`](https://github.com/SammlyCode/Sammly-Space/releases/download/v5.0.0/SHA256SUMS.txt) |

> **Important signing & runtime disclosures:**
> - This free, open-source build is **ad-hoc signed (`-`)** and **not notarized by Apple** (no paid Apple Developer account).
> - **Apple Silicon (`arm64`):** Built, tested, and verified across all 81 regression tests and Demo QA captures on Apple Silicon.
> - **Intel (`x86_64`):** Compiled and merged into the Universal Binary via `lipo`; **Intel hardware runtime has not been tested.**

### Quick Install & First Launch on macOS

1. Click the direct download link above to download `Sammly-Space-5.0.0-macOS-Universal.dmg`.
2. *(Optional & recommended)* Verify the SHA-256 checksum against `SHA256SUMS.txt`:
   ```bash
   shasum -a 256 ~/Downloads/Sammly-Space-5.0.0-macOS-Universal.dmg
   ```
3. Open the `.dmg` and drag **Sammly Space.app** into **Applications**.
4. **First Launch:** Because the open-source build is ad-hoc signed and unnotarized by Apple, modern macOS does not show **Open Anyway** in the first dialog. Choose either option to open safely without disabling system security:
   - **Option (1) — System Settings:** Click **Done** on the first dialog, then open **System Settings → Privacy & Security**, click **Open Anyway** next to *Sammly Space.app*, and confirm once.
   - **Option (2) — Quick Terminal Command:** Run this command once, then launch the app normally:
     ```bash
     xattr -dr com.apple.quarantine "/Applications/Sammly Space.app"
     ```
   - *Note:* Do **not** disable Gatekeeper globally. Sammly Space never requires `Full Disk Access`.

---

## Preview

<p align="center">
  <img src="docs/screenshots/03-overview-arabic.png" alt="Sammly Space Arabic Overview" width="880">
</p>

<p align="center">
  <img src="docs/screenshots/02-overview-dark.png" alt="Sammly Space Dark Mode Overview" width="880">
</p>

> *All screenshots were rendered from isolated Demo Mode using 100% synthetic data and contain zero personal files or paths.*

---

## Key Features

- **Direct Safe Cleaning (`Smart Clean`, `Trash`, `App Uninstaller`, `Startup Items`):** Clean verified idle regenerable caches, uninstall apps together with detected leftovers, manage `LaunchAgents`, and move large/duplicate files safely to macOS Trash with explicit confirmation and live free-space delta verification.
- **13.5× Faster Darwin Parallel POSIX Engine:** Uses POSIX `opendir`/`readdir`, `fts_open`, kernel `lstat`, and `DispatchQueue.concurrentPerform` (4,000-file benchmark dropped from `1005.4 ms` → `74.6 ms`).
- **Real Mode by Default & Instant Switching:** Always launches in **Real Mode** with automatic live disk capacity reading and immediately active `Quick Scan` and `Analyze Folder` controls. Demo Mode is opt-in per session with a clickable badge and a one-click banner button to switch straight to Real Mode & scan.
- **Native macOS Frosted Glass (Vibrancy):** True `NSVisualEffectView` (`.behindWindow`) surfaces paired with `.regularMaterial` cards and crisp `1px` specular borders for high contrast in Light and Dark modes, automatically falling back to solid high-contrast surfaces when `Reduce Transparency` or `Increase Contrast` is enabled.
- **Honest APFS Accounting:** Queries `diskutil apfs list -plist` to reconcile the Data volume, macOS System volumes, container overhead, and free unallocated space separately from selected-folder categories.
- **Where Did My Space Go? (Space Growth):** Compares strictly compatible snapshots (matching volume, roots, exclusions, scan kind, depth, and file limit), shows exact elapsed span, separates New / Missing / Not Measured items, and supports undoable Ignore on Largest Changes.
- **Smart Space Goal:** Track a target free-space goal (e.g., 120 GB) alongside a disk health pill and a local daily/weekly forecast.
- **Interactive Storage Explorer:** Treemap, real 2-level Sunburst (honestly labeled as a 1-level Ring when flat), and sortable List with live detail panel, breadcrumbs, Back navigation, and LTR path display inside Arabic RTL layouts.
- **Large Files & SHA-256 Duplicates:** Deduplicates overlapping roots and hardlinks by canonical `(st_dev, st_ino)`, skips symlinks and undownloaded iCloud placeholders, and verifies duplicates with on-demand SHA-256 hashing.
- **Workspace Guard & AI Tools:**
  - Groups linked Git worktrees under their canonical repository via `--git-common-dir` and offers preview-only loose-file suggestions without touching user files.
  - Detects local AI tools (Ollama, Codex, Antigravity, Cursor, VS Code, LM Studio, etc.), separating downloadable caches/models from protected user data, and reports local services passively without starting them.
- **Smart Cleanup Planner (Read-Only):** Risk-ordered, component-boundary protected (`/tmp/App` never falsely matches `/tmp/Apple`), protecting parents that contain protected children, with zero auto-delete.
- **Menu Bar Extra:** Lightweight `statfs` capacity refresh separated from directory traversal, with **Quick Scan** and one-shot **Analyze Folder**.
- **Privacy-by-Default Exports & 100% Local Operation:**
  - Shareable JSON and CSV exports use a strict redacted allowlist (`SanitizedExportReport`) by default — even when on-screen Privacy Mode is OFF.
  - Unredacted export requires an explicit action and warning confirmation.
  - Unified exclusion policy skips excluded folders and sensitive files (`.env`, private keys, credentials) before descending or opening.
  - Full English (LTR) and Arabic (RTL) bilingual UI with Light/Dark modes and `Reduce Motion` support.

---

## Screenshots

<table>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/05-storage-treemap.png" alt="Storage Explorer Treemap"><br>
      <sub><b>Storage Explorer (Treemap)</b></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/06-storage-sunburst.png" alt="Storage Explorer 2-Level Sunburst"><br>
      <sub><b>Storage Explorer (2-Level Sunburst)</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/07-space-growth.png" alt="Space Growth"><br>
      <sub><b>Where Did My Space Go? (Space Growth)</b></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/08-ai-tools.png" alt="AI Coding Tools Monitor"><br>
      <sub><b>AI Coding Tools Monitor</b></sub>
    </td>
  </tr>
  <tr>
    <td align="center" width="50%">
      <img src="docs/screenshots/09-projects.png" alt="Projects and Workspace Guard"><br>
      <sub><b>Projects &amp; Workspace Guard</b></sub>
    </td>
    <td align="center" width="50%">
      <img src="docs/screenshots/16-settings-about-arabic.png" alt="Settings and About in Arabic"><br>
      <sub><b>Settings &amp; About (Arabic RTL)</b></sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="docs/screenshots/04-menubar-popover.png" alt="Menu Bar Popover" width="380"><br>
  <sub><b>Menu Bar Popover</b></sub>
</p>

---

## How to Use

### 1. First Launch & Demo Mode
On first launch, a 5-step onboarding guides you through:
- Language (**System Default** / **العربية** / **English**).
- Usage persona (only controls which sections appear by default; changeable anytime).
- Allowed scan folders (no automatic Full Disk Access prompt).
- Optional **Preview with Demo Data** to explore every view safely with isolated synthetic data that never writes to your real history.

### 2. Quick Scan vs. Full Scan
- **Quick Scan:** Fast pass over your selected folders to refresh overview metrics and top-level explorer totals.
- **Full Scan:** Deeper traversal including large-file discovery to power accurate growth comparisons and cleanup planning.

### 3. Single-Folder Scan from the Menu Bar
Click the **Sammly Space** icon in the macOS menu bar:
- **Quick Scan:** Refresh stats without opening the full dashboard.
- **Analyze Folder:** Inspect any single folder in a one-shot, cancel-safe session without altering your saved scan roots.

### 4. Reading Growth Reports & Duplicates
- **Space Growth:** Pick a range (`Previous` / `24h` / `7d` / `30d`). Only strictly compatible snapshots are compared, paired with the local forecast and **Largest Changes** (with undoable Ignore).
- **Large & Duplicates:** Run on-demand **SHA-256** duplicate detection. Excluded directories and sensitive files are skipped before opening. Note that APFS copy-on-write shared blocks may reduce actual disk recovery when deleting matching files.

### 5. Enabling Developer Mode
- Developer sections (**AI Tools**, **Projects**, **Development**, **Services**) appear automatically if you select a developer persona during onboarding, or you can toggle **Developer Mode** anytime in **Settings**.
- To share diagnostics safely, open **Settings → Export** and use the default redacted JSON/CSV export.

---

## Privacy & Security

- **Zero** outbound network requests or cloud APIs.
- **Zero** telemetry, analytics, ads, or accounts.
- **Zero** automatic deletion or modification of user files or Git state.
- Local state lives under `~/Library/Application Support/Sammly Space/` (mode `0600`) and can be cleared anytime from Settings.
- See [Privacy Policy](PRIVACY.md), [Security Policy](SECURITY.md), and [Support Matrix](docs/SUPPORT-MATRIX.md).

---

## Building from Source

Zero third-party packages and no full Xcode required — just macOS 14+ and Apple Command Line Tools:

```bash
# Safe build-only output in .build/ (does NOT touch installed apps)
./scripts/build.sh

# Build release Universal DMG + SHA256SUMS.txt in dist/
./scripts/package-release.sh
```

See [docs/BUILDING.md](docs/BUILDING.md) and [docs/TESTING.md](docs/TESTING.md) for safe optional install and running the 81 regression tests.

## Documentation

- [Arabic README (النسخة العربية)](README.md)
- [Building from Source](docs/BUILDING.md)
- [Testing Guide](docs/TESTING.md)
- [Support Matrix](docs/SUPPORT-MATRIX.md)
- [Architecture](docs/ARCHITECTURE.md)
- [Changelog](CHANGELOG.md)
- [Privacy Policy](PRIVACY.md)
- [Security Policy](SECURITY.md)
- [License (Apache-2.0)](LICENSE)

---

<p align="center">
  <strong>Powered by Sammly Business Solutions — <a href="https://sammly.com">sammly.com</a></strong><br>
  <sub>Free and open source under the Apache-2.0 License.</sub>
</p>

# Changelog

## 5.0.0 (Build 500) — CleanMyMac-Class Power, Direct Safe Cleaning & 13.5× Faster Parallel POSIX Engine

### Major New Capabilities
- **Direct Safe Cleaning & Trash Execution (`SafeDeletionEngine`):**
  - Added direct safe cleaning/deletion inside **Cleanup Planner** (`Clean Selected` + separate `Empty Trash`), **Large & Duplicates** (per-file Move to Trash + `Trash Extras` per SHA-256 group keeping 1 copy), **Storage Explorer** (Move to Trash in Detail Panel), and **Overview** (**Smart Clean** button + **Clean Now** inside the Guaranteed Safe to Clean card).
  - Strict safety rails block `/`, `/System`, `/usr`, `/bin`, `/sbin`, `/dev`, `/cores`, `/private/var/db`, user home directory, top-level personal folders (`Desktop`, `Documents`, `Downloads`, `Library`, `Applications`, etc.), Sammly Space itself, and all user-configured `protectedPaths` in both directions.
  - All deletions default to recoverable macOS Trash (`FileManager.trashItem`) with explicit `NSAlert` confirmation, live progress HUD (`LiveCleaningHUD`), and real post-clean free-space delta measurement.
- **App Uninstaller & Leftover Cleaner:**
  - New **App Uninstaller** tab scans `/Applications` and `~/Applications` (skipping Apple system apps & Sammly Space), automatically finds leftovers across `Application Support`, `Caches`, `Preferences`, `Containers`, `Group Containers`, `Saved Application State`, and `Logs`, displays total size, checks running status, and uninstalls app + leftovers to Trash in one click.
- **Startup & Background Items (`LaunchAgents`):**
  - New **Startup Items** tab inspects `~/Library/LaunchAgents` (reversible Disable/Enable via `launchctl` + `.disabled` suffix, Reveal in Finder, Move to Trash) and `/Library/LaunchAgents` (read-only).
- **Smart One-Click Clean:** Prominent **Smart Clean** button next to `Quick Scan` on Overview that aggregates guaranteed-safe idle caches and launches pre-checked safe cleanup after confirmation.

### Performance — 13.5× Faster Scanner Engine
- Rust (`cargo`/`rustc`) was not installed in the build environment, so to maintain a zero-dependency Universal (`arm64` + `x86_64`) build, replaced the `FileManager.enumerator` / `URL.resourceValues` hot path with a **Darwin Parallel POSIX Engine** (`opendir`/`readdir` + `fts_open` + kernel `lstat` + `DispatchQueue.concurrentPerform` + `autoreleasepool` + lock-guarded `(st_dev, st_ino)` deduplication + pre-normalized `ScanPolicy` checks).
- **Measured Benchmark (4,000 files / 80 subdirectories, 16,384,000 allocated bytes):**
  - **v4.0.3 Baseline:** `1005.4 ms` avg (`991.6 / 1014.0 / 1010.5 ms`)
  - **v5.0.0 Parallel POSIX:** **`74.6 ms` avg** (`77.2 / 81.8 / 76.7 / 67.5 / 69.8 ms`) — **13.5× speedup**

### Visual Polish
- Enlarged the circular Sammly Space logo in the Sidebar header to **`42×42 pt`** with soft cyan glow next to `Sammly Space` `v5.0.0`.
- Upgraded Sidebar to true native **`NSVisualEffectView` (`.sidebar`, `.behindWindow`, `.active`)** with zero opaque color wash, placed safely outside `.id(store.effectiveLanguage)` so RTL ↔ LTR switching stays crash-free.

### Verification
- Expanded regression suite to **81** passing tests including `SafeDeletionEngine` protection & Trash checks, `AppUninstallerDetector` leftover discovery, and `StartupItemsDetector` plist parsing.

## 4.0.3 (Build 403) — Safe Cleanup Pre-Selection, Interactive Overview, Richer Glass & Clean Titlebar

### Enhancements & Fixes
- **Guaranteed Safe Cleanup (`SafeCacheDetector` + Pre-Selection):**
  - Automatically detects verified 100% regenerable developer/build caches (`Xcode DerivedData`, `Gradle`, `npm`, `pnpm`, `uv`, `Homebrew`, `pip`, `CocoaPods`, `Yarn`) and verifies related processes are idle before marking them `isGuaranteedSafe`.
  - Shows a **«Guaranteed Safe to Clean / مساحة مضمونة للتنظيف الآن»** summary card right on `OverviewView` after scans with a direct button to open **Cleanup Planner**.
  - Inside **Cleanup Planner**, splits items into **Safe & Guaranteed to Clean** (auto-checked by default) and **Review Required** (never auto-checked), with an explicit **Move Selected to Trash** button protected by an `NSAlert` confirmation dialog using recoverable macOS Trash (`trashItem`) and immediate capacity refresh.
- **Interactive Overview Cards & Badges:**
  - All 4 KPI cards (`Projects`, `AI Tools`, `Large Files`, `Services` — and Everyday persona cards) are now clickable buttons with hover highlights, chevrons, and pointing-hand cursors jumping straight to their tabs.
  - `Partial Coverage` badge opens **Full Disk Access** (or Scanning settings) directly; `Selected Folders Distribution` opens **Storage Explorer**.
- **Richer Native Frosted Glass:** Upgraded detail window vibrancy to `.hudWindow` (`state: .active`, `blendingMode: .behindWindow`) with significantly lighter tint overlays so the desktop wallpaper blurs softly behind crisp, high-contrast glass cards (still honoring `Reduce Transparency` and `Increase Contrast`).
- **Fixed Window Title Overlap:** Set `window.titleVisibility = .hidden` alongside comfortable top padding so `"Sammly Space"` never collides with the host Mac heading in English LTR or Arabic RTL.
- **Tests:** Expanded regression suite to **69** passing tests verifying `CleanupPlannerEngine.defaultSelectedIDs` auto-checks only idle guaranteed-safe unprotected caches.

## 4.0.2 (Build 402) — Default Scan Roots, Real APFS System Volumes & Sidebar Contrast

### Fixes
- **Rich Real Data on First Quick Scan:**
  - `AppSettings.defaultScanRoots()` automatically populates existing user folders (`~/Desktop`, `~/Downloads`, `~/Documents`, `~/Applications`) when `scanRoots` is empty (fresh install or upgrades from earlier versions), so the very first `Quick Scan` immediately renders **Selected Folders Distribution** and **Storage Explorer**.
  - `AppSettings.defaultWorkspaceRoots()` auto-discovers common developer directories (`~/Applications/ai-Apps`, `~/Projects`, `~/Developer`, `~/Code`, `~/workspace`, `~/repos`) so **Projects** shows real Git repositories immediately instead of `0`.
  - Enabled **Large Files** scanning during `Quick Scan` (`timeoutSeconds: 18`, depth `2` for Explorer) so `Large Files` and treemap/sunburst drill-down populate on first scan.
- **Fixed APFS `System volumes: 0 B`:** Modern macOS `diskutil apfs list -plist` omits `MountPoint` and uses `CapacityInUse` instead of `CapacityConsumed`. `VolumeAccountingEngine.inspect(volumePath:)` now matches the exact BSD device identifier (`statfs.f_mntfromname` → `disk3s5`) and reads `CapacityInUse`, accurately displaying real `System`/`Preboot`/`VM`/`Recovery`/`Update` volume sizes reconciled to the container ceiling.
- **Full Disk Access Prompt:** When macOS restricts reading folders (`permissionDeniedCount > 0`), `OverviewView` displays a dismissible banner with a direct button opening **System Settings → Privacy & Security → Full Disk Access**.
- **Sidebar Selected Icon Contrast:** Fixed invisible blue-on-blue icon on the active sidebar row by rendering both icon and label in crisp `.white` over an explicit `SpaceTheme.primary` rounded row background across both Light and Dark modes (with subtle translucent hover states).
- **Tests:** Expanded regression suite to **67** passing tests verifying default scan roots and live APFS `CapacityInUse` + System volume reconciliation.

## 4.0.1 (Build 401) — Stability, Live Scan HUD & Native Motion

### Fixes
- **System-Matched Default Language:** Fresh installs now always save `AppLanguage.system` and follow `Locale.preferredLanguages` (English on English Macs, Arabic on Arabic Macs, English fallback for unsupported languages), without being overridden by legacy v2 `sm.lang` defaults.
- **Fixed RTL ↔ LTR Crash (`_postWindowNeedsUpdateConstraints`):**
  - Isolated the root `NSVisualEffectView` background completely outside the language-scoped `.id(store.effectiveLanguage)` content subtree in `SpaceRootView`.
  - Replaced `NSVisualEffectView` inside `NavigationSplitView`'s sidebar with a lightweight pure-SwiftUI translucent tint over the root native glass surface so switching between Arabic and English never tears down or flips AppKit visual effect views mid-layout.
  - Set `translatesAutoresizingMaskIntoConstraints = true` and `autoresizingMask = [.width, .height]` on `VisualEffectBackground` and `WindowGlassConfigurator`, and deferred all window frame/minSize/opacity updates outside `NSHostingView.layout()` via `DispatchQueue.main.async`.
  - Added safe `AppStore.setLanguage(_:)` with `Transaction.disablesAnimations = true` and disabled segmented-control spring animation on the language picker.

### Enhancements
- **Live Scanning HUD:** Clicking `Quick Scan` or `Analyze Folder` now displays a frosted-glass **Live Scanning HUD** with a rotating radar sweep disk icon, live `.contentTransition(.numericText())` file & byte counters, active folder path (privacy-redacted when enabled), sweeping progress bar, **Cancel** button, minimum crisp visual sweep (`~480ms`), and a green `checkmark.circle.fill` bounce animation on completion.
- **Native SF Symbols Motion (`macOS 14+`):** Added balanced native `symbolEffect` animations across the Sidebar (bounce on select/hover + active glow), KPI/Service/AI/Project cards (bounce on scan refresh & pulse/variableColor on active items), Menu Bar & action buttons, and the Sammly circular logo mark (outer ring rotates with a soft cyan aura while scanning only). Strictly respects `Reduce Motion`.
- **Tests:** Expanded regression suite to **65** passing tests covering system language resolution and fallback.

## 4.0.0 (Build 400) — Stable Release

### Highlights
- **Real Mode by Default:** The app now always launches in **Real Mode** (`demoMode = false`), including after restarts or upgrades from `v3.0.0-beta.2` where `settings.json` previously saved `demoMode: true`. `Demo Mode` is strictly opt-in per session (or via `--render-demo-qa`) and is never persisted across launches.
- **Instant Live Disk Reading & Unblocked Controls:** On launch in Real Mode, Sammly Space automatically reads live APFS container capacity (`liveVolumeAccounting` + `statfs`) and displays real disk numbers right away before your first folder scan. `Quick Scan` and `Analyze Folder` work immediately on your real Mac.
- **One-Click Switch from Demo Mode:** Clicking `Quick Scan`, `Full Scan`, or `Analyze Folder` while in Demo Mode now opens a clear, actionable banner with a **«Switch to Real Mode & Scan / التبديل للوضع الحقيقي والفحص الآن»** button. The `Demo Mode` badge in the sidebar, header, and menu bar popover is also clickable for instant switching back to Real Mode.
- **Native macOS Frosted Glass (Vibrancy):** Replaced opaque backgrounds with native `NSVisualEffectView` (`blendingMode = .behindWindow`) using `.sidebar` for the sidebar and `.underWindowBackground` with balanced tinted overlays for the main canvas. Cards use `.regularMaterial` layered surfaces with crisp `1px` specular gradient borders for high contrast in both Light and Dark modes. Automatically falls back to opaque high-contrast surfaces when **Reduce Transparency** or **Increase Contrast** is enabled in System Settings.
- **Larger Balanced Default Window & Layout:** Default window size now scales comfortably to ~85% of `visibleFrame` (centered, targeting `1320×860`, minimum `1060×720`) with automatic position/size persistence via `FrameAutosaveName` (`SammlySpaceMainWindow`). Tightened `OverviewView` spacing so the APFS hero card, folder distribution, 4 KPI cards, **Free Space Trend** chart, and **Quick Actions** all fit cleanly without clipping.
- **Stable Version & Documentation:** Promoted from Beta to stable **`4.0.0`** (`CFBundleVersion = 400`), removed `beta` tags across app UI/scripts/DMG/docs, updated first-launch Gatekeeper instructions with both System Settings and `xattr` Terminal options, added new v4.0.0 regression tests, and regenerated all Retina Demo QA screenshots with the frosted glass design.

## 3.0.0-beta.2 (Build 301)

### Release-Blocker Fixes
- **Privacy on Export:** Replaced raw `SpaceSnapshot` encoding with strict allowlist `SanitizedExportReport`. Shareable JSON and CSV exports are redacted by default even when on-screen Privacy Mode is OFF. Write failures now report errors and never trigger a success toast.
- **Demo Mode Isolation:** Split `explorerStack`, `selectedExplorerNodeID`, `explorerSearchQuery`, `explorerSortOrder`, `duplicateGroups`, and one-shot snapshots into separate `realSession` and `demoSession` state with `sessionEpoch` invalidation for in-flight tasks. Disabled Finder reveal in Demo Mode.
- **Unified Scan & Exclusion Policy:** Enforced `ScanPolicy` with component-boundary matching before descending into directories or opening files across measurement, large-file, and SHA-256 duplicate engines (including excluded folders passed directly as roots). Enforced exact byte-count & pre/post modification checks during hashing. Made `Analyze Folder` one-shot and cancel-safe.
- **Measurement Accuracy:** Deduplicated overlapping roots and hardlinks by canonical `(st_dev, st_ino)`. Fixed double counting between root and child directories so category sums match unique allocated totals (10 GiB child = 10; +2 GiB direct file + child as extra root = 12). Separated APFS container chart from selected-folder distribution. Separated AI tool downloadable caches/models from user data/settings/history and marked capped walks as partial. Fixed `CleanupPlannerEngine` boundary protection (`/tmp/App` vs `/tmp/Apple`), parent-of-protected-child safety, overlap deduplication, and replaced `hashValue` with deterministic SHA-256 `StableID`.
- **Safe Build Script:** Made `scripts/build.sh` build-only by default. Optional `--install` validates destination (no symlinks, `.app` suffix, matching `CFBundleIdentifier`), stages & verifies signature before atomic backup swap, and rolls back automatically on failure.

### Branding, UI & Motion
- Built app icon (`AppIcon-1024.png`, `AppIcon.icns`) and menu bar template icons around the official circular Sammly emblem inside a segmented APFS storage ring.
- Added Sammly circular logo and bilingual signature (`Powered by Sammly — sammly.com` / `منتج من صمملي — sammly.com`) in Onboarding, Sidebar footer, About, and Menu Bar popover.
- Added native motion: `.contentTransition(.numericText())`, active-only SF Symbol animations, and spring transitions respecting `Reduce Motion`.
- Made all 11 Settings tabs interactive and persisted across relaunch. Added `Analyze Folder` to Menu Bar.
- Added Explorer detail panel, breadcrumbs, Back button, sortable List, and 2-level Sunburst label honesty.
- Added strict `DiffEngine` compatibility, elapsed duration display, Largest Changes with undoable Ignore, and Smart Space Goals.
- Grouped Git worktrees by `--git-common-dir`, added preview-only loose-file suggestions, and honest `Unknown` service metadata.

### Performance & Packaging
- Wrapped `FileManager.enumerator` loops across scanner, large-file, duplicate, and AI tool detectors in `autoreleasepool` to flatten cumulative RSS across repeated scans.
- Added `LICENSE` (Apache-2.0) and activated GitHub Actions CI (`.github/workflows/ci.yml`).
- Separated lightweight `statfs` Menu Bar capacity refresh from directory traversal.
- Moved subprocess pipe draining off `MainActor` to avoid deadlocks; added timeouts and cooperative cancellation inside large-file and duplicate scans.
- Added `docs/SUPPORT-MATRIX.md`.
- Deferred HTML export, printing, and Quick Look (no stub buttons).

## 3.0.0-beta.1 (Build 300)
- Initial native pure-Swift V3 redesign and public-ready independent review package.

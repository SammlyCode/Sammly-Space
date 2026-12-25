# Changelog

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

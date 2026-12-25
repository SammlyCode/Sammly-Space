# Sammly Space (`3.0.0-beta.2`)

**Know where your space goes.**

A native, local-only, privacy-first macOS storage intelligence app built with Swift, SwiftUI, AppKit, and Swift Charts. Zero Electron, zero cloud calls, zero telemetry, and zero automatic file deletion.

Powered by **Sammly Business Solutions** — [sammly.com](https://sammly.com)

> **Beta Status Notice:** Currently in public pre-release (`3.0.0-beta.2`, build `301`). Licensed under the [Apache License 2.0](LICENSE).

## Key Features

- **Honest APFS Accounting:** Queries `diskutil apfs list -plist` to reconcile Data volume, macOS System volumes, container overhead, and free unallocated space separately from selected-folder categories.
- **Single-Counted Multi-Root Scanning:** Deduplicates overlapping scan roots and hardlinks by canonical `(st_dev, st_ino)` identity, skips symlinks and iCloud placeholders without triggering downloads, and marks restricted/capped scans as partial coverage.
- **Unified Exclusion & Sensitivity Policy:** Exclusions are enforced *before* descending into directories or opening files across measurement, large-file discovery, and SHA-256 duplicate scanning — even when an excluded folder is passed directly as a root.
- **Where Did My Space Go? (Space Growth):** Compares strictly compatible snapshots (matching volume, roots, exclusions, scan kind, depth, and file limit), shows exact elapsed span, distinguishes New / Missing / Not Measured items, and supports undoable Ignore on Largest Changes.
- **Interactive Storage Explorer:** Treemap, real 2-level Sunburst (labeled as 1-level Ring when flat), and sortable List with live detail panel, breadcrumbs, Back navigation, and LTR path display inside Arabic RTL layouts.
- **Workspace Guard & Projects:** Groups linked Git worktrees under their canonical repository via Git common directory identity, separates independent clones, provides preview-only loose-file organization suggestions, and offers optional sibling-copy alerts.
- **AI Tools & Local Services (Passive Read-Only):** Separates downloadable caches/models from protected user data/settings/history, distinguishes installed apps from leftover folders, and reports `Unknown` when service versions or uptimes cannot be measured without starting any service.
- **Privacy-by-Default Exports:** Shareable JSON and CSV exports use a strict redacted allowlist by default even when on-screen Privacy Mode is OFF. Full unredacted export requires an explicit warning confirmation.
- **Smart Cleanup Planner:** Read-only, risk-ordered, component-boundary protected (protects parent folders containing protected children; `/tmp/App` never falsely matches `/tmp/Apple`). Historical items are excluded from current totals.
- **Bilingual Native UI & Menu Bar:** Full English (LTR) and Arabic (RTL) support, Light & Dark modes, `.contentTransition(.numericText())`, active-only SF Symbols, Spring transitions respecting `Reduce Motion`, and a persistent `MenuBarExtra` with Quick Scan and Analyze Folder.

## Quick Build (Build-Only Default)

```bash
./scripts/build.sh
```

The app bundle is built into `.build/Sammly Space.app` with a local ad-hoc signature and does **not** overwrite any installed app. See [`docs/BUILDING.md`](docs/BUILDING.md) and [`docs/TESTING.md`](docs/TESTING.md) for safe optional install and verification instructions.

## Documentation

- [Arabic README](README.ar.md)
- [Privacy Policy](PRIVACY.md)
- [Building from Source](docs/BUILDING.md)
- [Testing Guide](docs/TESTING.md)
- [Support Matrix](docs/SUPPORT-MATRIX.md)
- [Architecture](docs/ARCHITECTURE.md)
- [License (Apache-2.0)](LICENSE)

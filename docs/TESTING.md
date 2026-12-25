# Testing Guide — Sammly Space (`3.0.0-beta.2`)

All tests run against isolated synthetic temporary directories and never touch personal files, user settings, or installed apps.

## Run Regression & Unit Test Suite

```bash
TMPB="$(mktemp -d)"
swiftc \
  Sources/SammlySpace/Core/Models.swift \
  Sources/SammlySpace/Core/DemoData.swift \
  Sources/SammlySpace/Core/Engines.swift \
  Sources/SammlySpace/Core/Detectors.swift \
  Sources/SammlySpace/Core/AppStore.swift \
  Tests/SammlySpaceTests.swift \
  -o "$TMPB/sammly-tests" \
  -O -parse-as-library -swift-version 5 -target arm64-apple-macos14.0 \
  -framework SwiftUI -framework AppKit -framework Charts \
  -framework ServiceManagement -framework UserNotifications -framework CryptoKit
"$TMPB/sammly-tests"
rm -rf "$TMPB"
```

## Covered Regression Areas

1. Binary/Decimal unit precision and APFS container reconciliation.
2. `StableID` determinism (no `hashValue`).
3. Component-boundary path protection (`/tmp/App` vs `/tmp/Apple`), parent protection when containing protected child, parent-child overlap deduplication, and historical-item exclusion.
4. Strict `DiffEngine` compatibility (`volumeID`, `scanRoots`, `excludedPaths`, `scanKind`, `maxDepth`, `fileLimitPerDir`).
5. Allowlist JSON & CSV export final bytes verification (Arabic text, commas, quotes, formula neutralization, unwritable destination error handling).
6. Demo Mode session isolation and `sessionEpoch` invalidation.
7. Deterministic overlapping-roots acceptance test (10 GiB child = 10 not 20; +2 GiB direct file + child as extra root = 12).
8. Unified exclusion policy proof via `onFileOpenForHash` read counter (`0` opens inside excluded directories, including excluded folder passed directly as root).
9. Hardlinks, broken symlinks, strict SHA-256 size-mismatch rejection, and missing/restricted directory partial coverage.
10. Settings persistence round-trip across relaunch, all optional automation OFF by default, and lightweight `quickCapacity` check.

## Render Synthetic Demo Screenshots

```bash
".build/Sammly Space.app/Contents/MacOS/SammlySpace" --render-demo-qa /tmp/sammly-demo-qa
```

# Building Sammly Space from Source

Sammly Space requires **zero** third-party packages, **zero** npm/pip dependencies, and does **not** require full Xcode.

## Requirements

- macOS 14.0 or later
- Apple Command Line Tools (`xcode-select --install`) with Swift 5.9+ (tested on Swift 6.3 / macOS 26.4 SDK)

## Default Safe Build (Build-Only)

```bash
chmod +x scripts/build.sh
./scripts/build.sh
```

Output bundle: `.build/Sammly Space.app` (signed locally with an ad-hoc development signature `codesign --sign -`).

By default, `scripts/build.sh` **never** overwrites or deletes any installed app in `~/Applications/`.

## Cross-Compiling Intel (`x86_64`)

```bash
BUILD_ARCH=x86_64 ./scripts/build.sh
```

Note: Building `x86_64` confirms compilation only; Intel runtime behavior has not been tested on Apple Silicon hardware.

## Optional Transactional Install

To explicitly install into `~/Applications/Sammly Space.app` (or a custom `INSTALL_DEST` ending in `.app`):

```bash
./scripts/build.sh --install
```

The installer verifies:
1. Destination ends with `.app` and is **not** a symlink.
2. Any existing bundle at destination matches `CFBundleIdentifier == com.sammly.mac-storage-manager`.
3. Staged copy passes `codesign --verify --strict` before swapping.
4. Existing app is backed up and automatically rolled back if swap or post-swap verification fails.

## Regenerating Icons

```bash
swift assets/generate_icons.swift assets
iconutil -c icns assets/AppIcon.iconset -o assets/AppIcon.icns
rm -rf assets/AppIcon.iconset
```

## Packaging a GitHub Release DMG

```bash
chmod +x scripts/package-release.sh
./scripts/package-release.sh
```

This runs the 54 regression tests, compiles `arm64` and `x86_64`, combines them into a Universal binary via `lipo`, signs ad-hoc (unless `MACOS_SIGN_IDENTITY` is set), builds a compressed UDZO `.dmg` with an `Applications` symlink, and generates `dist/Sammly-Space-3.0.0-beta.2-macOS-Universal.dmg.sha256` and `dist/SHA256SUMS.txt`.

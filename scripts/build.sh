#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/Sources/SammlySpace"
ASSETS="$ROOT/assets"
BUILD_DIR="$ROOT/.build"
APP_NAME="Sammly Space.app"
BUNDLE="$BUILD_DIR/$APP_NAME"
EXPECTED_BUNDLE_ID="com.sammly.mac-storage-manager"
APP_VERSION="5.0.0"
APP_BUILD="500"
INSTALL_DEST="${INSTALL_DEST:-$HOME/Applications/$APP_NAME}"
ARCH="${BUILD_ARCH:-arm64}"
MIN_OS="${MIN_OS:-14.0}"

DO_INSTALL=0
for arg in "$@"; do
  case "$arg" in
    --install) DO_INSTALL=1 ;;
    --help|-h)
      echo "Usage: $0 [--install]"
      echo "  Default: build-only inside .build/ (does NOT touch installed app)."
      echo "  --install: safely stage, verify, back up, and swap into \$INSTALL_DEST."
      exit 0
      ;;
    *)
      echo "ERROR: Unknown argument: $arg" >&2
      exit 2
      ;;
  esac
done

echo "=== Building Sammly Space ${APP_VERSION} (${ARCH}, macOS ${MIN_OS}+) ==="
rm -rf "$BUNDLE"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"

if [ ! -f "$ASSETS/AppIcon.icns" ]; then
  swift "$ASSETS/generate_icons.swift" "$ASSETS"
  iconutil -c icns "$ASSETS/AppIcon.iconset" -o "$ASSETS/AppIcon.icns"
  rm -rf "$ASSETS/AppIcon.iconset"
fi

SOURCES=(
  "$SRC/Core/Models.swift"
  "$SRC/Core/DemoData.swift"
  "$SRC/Core/Engines.swift"
  "$SRC/Core/Detectors.swift"
  "$SRC/Core/AppStore.swift"
  "$SRC/UI/DesignSystem.swift"
  "$SRC/UI/OnboardingView.swift"
  "$SRC/UI/PrimaryViews.swift"
  "$SRC/UI/SecondaryViews.swift"
  "$SRC/UI/CleanerModulesView.swift"
  "$SRC/UI/MenuBarV3View.swift"
  "$SRC/App/SammlySpaceApp.swift"
)

swiftc "${SOURCES[@]}" \
  -o "$BUNDLE/Contents/MacOS/SammlySpace" \
  -O \
  -parse-as-library \
  -swift-version 5 \
  -target "${ARCH}-apple-macos${MIN_OS}" \
  -framework SwiftUI \
  -framework AppKit \
  -framework Charts \
  -framework ServiceManagement \
  -framework UserNotifications \
  -framework CryptoKit

cp "$ASSETS/AppIcon.icns" "$BUNDLE/Contents/Resources/AppIcon.icns"
cp "$ASSETS/MenuBarTemplate.png" "$BUNDLE/Contents/Resources/MenuBarTemplate.png"
cp "$ASSETS/MenuBarTemplate@2x.png" "$BUNDLE/Contents/Resources/MenuBarTemplate@2x.png"
if [ -f "$ASSETS/sammly-icon.png" ]; then
  cp "$ASSETS/sammly-icon.png" "$BUNDLE/Contents/Resources/sammly-icon.png"
fi

cat > "$BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleDisplayName</key>
  <string>Sammly Space</string>
  <key>CFBundleExecutable</key>
  <string>SammlySpace</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>${EXPECTED_BUNDLE_ID}</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleLocalizations</key>
  <array>
    <string>en</string>
    <string>ar</string>
  </array>
  <key>CFBundleName</key>
  <string>Sammly Space</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${APP_VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${APP_BUILD}</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>LSMinimumSystemVersion</key>
  <string>14.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
  <key>NSHumanReadableCopyright</key>
  <string>Copyright © 2026 Sammly Business Solutions.</string>
</dict>
</plist>
PLIST

echo "=== Local ad-hoc development signature ==="
codesign --force --deep --sign - "$BUNDLE"
codesign --verify --verbose=2 "$BUNDLE"

# Default is build-only!
if [ "$DO_INSTALL" -ne 1 ]; then
  echo "BUILT (build-only default; pass --install to install): $BUNDLE"
  du -sh "$BUNDLE"
  exit 0
fi

# === Safe transactional optional install ===
# 1. Validate destination path (must end in .app, must NOT be a symlink, parent must exist)
case "$INSTALL_DEST" in
  *.app) ;;
  *)
    echo "ERROR: INSTALL_DEST must end with .app (got: $INSTALL_DEST)" >&2
    exit 1
    ;;
esac

if [ -L "$INSTALL_DEST" ]; then
  echo "ERROR: INSTALL_DEST is a symlink; refusing to overwrite: $INSTALL_DEST" >&2
  exit 1
fi

PARENT_DIR="$(dirname "$INSTALL_DEST")"
if [ ! -d "$PARENT_DIR" ]; then
  echo "ERROR: Parent directory does not exist: $PARENT_DIR" >&2
  exit 1
fi

# 2. Verify existing destination bundle identity before replacing
if [ -e "$INSTALL_DEST" ]; then
  EXISTING_PLIST="$INSTALL_DEST/Contents/Info.plist"
  if [ ! -f "$EXISTING_PLIST" ]; then
    echo "ERROR: Existing destination is not a valid app bundle (missing Info.plist): $INSTALL_DEST" >&2
    exit 1
  fi
  EXISTING_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$EXISTING_PLIST" 2>/dev/null || echo '')"
  if [ "$EXISTING_ID" != "$EXPECTED_BUNDLE_ID" ]; then
    echo "ERROR: Bundle ID mismatch at destination ($EXISTING_ID != $EXPECTED_BUNDLE_ID). Refusing to overwrite!" >&2
    exit 1
  fi
fi

# 3. Stage into sibling temporary directory & verify BEFORE touching destination
STAGE="${INSTALL_DEST}.staging-$$"
BACKUP="${INSTALL_DEST}.backup-$$"
rm -rf "$STAGE" "$BACKUP"

cleanup_stage() {
  rm -rf "$STAGE"
}
trap cleanup_stage EXIT

ditto "$BUNDLE" "$STAGE"
if ! codesign --verify --strict "$STAGE" >/dev/null 2>&1; then
  echo "ERROR: Staged bundle failed signature verification. Destination untouched." >&2
  exit 1
fi

STAGED_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$STAGE/Contents/Info.plist" 2>/dev/null || echo '')"
if [ "$STAGED_ID" != "$EXPECTED_BUNDLE_ID" ]; then
  echo "ERROR: Staged bundle ID mismatch ($STAGED_ID != $EXPECTED_BUNDLE_ID). Destination untouched." >&2
  exit 1
fi

# 4. Atomic backup + swap with automatic rollback on failure
if [ -e "$INSTALL_DEST" ]; then
  mv "$INSTALL_DEST" "$BACKUP"
fi

if ! mv "$STAGE" "$INSTALL_DEST"; then
  echo "ERROR: Swap failed! Rolling back previous app..." >&2
  if [ -e "$BACKUP" ] && [ ! -e "$INSTALL_DEST" ]; then
    mv "$BACKUP" "$INSTALL_DEST"
  fi
  exit 1
fi

# Verify installed bundle before removing backup
if ! codesign --verify --strict "$INSTALL_DEST" >/dev/null 2>&1; then
  echo "ERROR: Post-swap verification failed! Rolling back previous app..." >&2
  rm -rf "$INSTALL_DEST"
  if [ -e "$BACKUP" ]; then
    mv "$BACKUP" "$INSTALL_DEST"
  fi
  exit 1
fi

if [ -e "$BACKUP" ]; then
  rm -rf "$BACKUP"
fi

echo "INSTALLED SAFELY: $INSTALL_DEST"
du -sh "$INSTALL_DEST"

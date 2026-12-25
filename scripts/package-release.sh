#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/Sources/SammlySpace"
ASSETS="$ROOT/assets"
DIST_DIR="$ROOT/dist"
APP_NAME="Sammly Space.app"
EXPECTED_BUNDLE_ID="com.sammly.mac-storage-manager"
APP_VERSION="5.0.0"
APP_BUILD="500"
MIN_OS="${MIN_OS:-14.0}"
ARCH_MODE="${RELEASE_ARCH:-universal}" # universal | arm64 | x86_64

FORCE=0
while [ "$#" -gt 0 ]; do
  case "$1" in
    --arch)
      shift
      ARCH_MODE="${1:-universal}"
      ;;
    --force)
      FORCE=1
      ;;
    --help|-h)
      echo "Usage: $0 [--arch universal|arm64|x86_64] [--force]"
      echo "  Builds a clean release DMG + SHA-256 checksums inside dist/."
      echo "  Follows the Sammly-KeySwitch packaging layout (Applications symlink + UDZO DMG)."
      echo "  Defaults to ad-hoc signing unless MACOS_SIGN_IDENTITY is set."
      exit 0
      ;;
    *)
      echo "ERROR: Unknown argument: $1" >&2
      exit 2
      ;;
  esac
  shift
done

[[ "$(uname -s)" == "Darwin" ]] || { echo "ERROR: Run on macOS." >&2; exit 1; }
xcode-select -p >/dev/null 2>&1 || { echo "ERROR: Run xcode-select --install first." >&2; exit 1; }

if [[ -n "${MACOS_NOTARY_PROFILE:-}" && -z "${MACOS_SIGN_IDENTITY:-}" ]]; then
  echo "ERROR: Notarization requires MACOS_SIGN_IDENTITY (Developer ID Application)." >&2
  exit 1
fi
if [[ -n "${MACOS_NOTARY_PROFILE:-}" && "${MACOS_SIGN_IDENTITY:-}" != 'Developer ID Application:'* ]]; then
  echo "ERROR: Notarization requires a Developer ID Application signing identity." >&2
  exit 1
fi

case "$ARCH_MODE" in
  universal) DMG_NAME="Sammly-Space-${APP_VERSION}-macOS-Universal.dmg"; ARCHS=(arm64 x86_64) ;;
  arm64)     DMG_NAME="Sammly-Space-${APP_VERSION}-macOS-arm64.dmg"; ARCHS=(arm64) ;;
  x86_64)    DMG_NAME="Sammly-Space-${APP_VERSION}-macOS-x86_64.dmg"; ARCHS=(x86_64) ;;
  *) echo "ERROR: Invalid --arch: $ARCH_MODE (expected universal, arm64, or x86_64)" >&2; exit 2 ;;
esac

mkdir -p "$DIST_DIR"
DMG_PATH="$DIST_DIR/$DMG_NAME"
if [[ -e "$DMG_PATH" && "$FORCE" -ne 1 ]]; then
  echo "ERROR: Output already exists: $DMG_PATH (pass --force to overwrite)." >&2
  exit 1
fi
rm -f "$DMG_PATH" "${DMG_PATH}.sha256"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/sammly-space-release.XXXXXXXX")"
trap 'rm -rf "$WORK"' EXIT

BUNDLE="$WORK/stage/$APP_NAME"
mkdir -p "$BUNDLE/Contents/MacOS" "$BUNDLE/Contents/Resources"

if [ ! -f "$ASSETS/AppIcon.icns" ]; then
  swift "$ASSETS/generate_icons.swift" "$ASSETS"
  iconutil -c icns "$ASSETS/AppIcon.iconset" -o "$ASSETS/AppIcon.icns"
  rm -rf "$ASSETS/AppIcon.iconset"
fi

CORE_SOURCES=(
  "$SRC/Core/Models.swift"
  "$SRC/Core/DemoData.swift"
  "$SRC/Core/Engines.swift"
  "$SRC/Core/Detectors.swift"
  "$SRC/Core/AppStore.swift"
)

ALL_SOURCES=(
  "${CORE_SOURCES[@]}"
  "$SRC/UI/DesignSystem.swift"
  "$SRC/UI/OnboardingView.swift"
  "$SRC/UI/PrimaryViews.swift"
  "$SRC/UI/SecondaryViews.swift"
  "$SRC/UI/CleanerModulesView.swift"
  "$SRC/UI/MenuBarV3View.swift"
  "$SRC/App/SammlySpaceApp.swift"
)

echo "=== Running regression test suite (arm64) ==="
swiftc "${CORE_SOURCES[@]}" "$ROOT/Tests/SammlySpaceTests.swift" \
  -o "$WORK/sammly-tests" \
  -O -parse-as-library -swift-version 5 -target "arm64-apple-macos${MIN_OS}" \
  -framework SwiftUI -framework AppKit -framework Charts \
  -framework ServiceManagement -framework UserNotifications -framework CryptoKit
"$WORK/sammly-tests"

SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
BIN_PATHS=()
for arch in "${ARCHS[@]}"; do
  echo "=== Compiling Sammly Space ${APP_VERSION} (${arch}, macOS ${MIN_OS}+) ==="
  OUT_BIN="$WORK/SammlySpace-${arch}"
  xcrun swiftc "${ALL_SOURCES[@]}" \
    -o "$OUT_BIN" \
    -O -parse-as-library -swift-version 5 \
    -target "${arch}-apple-macos${MIN_OS}" \
    -sdk "$SDK_PATH" \
    -framework SwiftUI \
    -framework AppKit \
    -framework Charts \
    -framework ServiceManagement \
    -framework UserNotifications \
    -framework CryptoKit
  BIN_PATHS+=("$OUT_BIN")
done

if [ "${#BIN_PATHS[@]}" -gt 1 ]; then
  echo "=== Creating Universal binary with lipo ==="
  xcrun lipo -create "${BIN_PATHS[@]}" -output "$BUNDLE/Contents/MacOS/SammlySpace"
  xcrun lipo "$BUNDLE/Contents/MacOS/SammlySpace" -verify_arch "${ARCHS[@]}"
  xcrun lipo "$BUNDLE/Contents/MacOS/SammlySpace" -archs
else
  cp "${BIN_PATHS[0]}" "$BUNDLE/Contents/MacOS/SammlySpace"
fi
chmod +x "$BUNDLE/Contents/MacOS/SammlySpace"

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
plutil -lint "$BUNDLE/Contents/Info.plist"

if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
  echo "=== Signing with Developer ID: $MACOS_SIGN_IDENTITY ==="
  codesign --force --deep --options runtime --timestamp --sign "$MACOS_SIGN_IDENTITY" "$BUNDLE"
else
  echo "=== Signing with local ad-hoc signature (unnotarized open-source build) ==="
  codesign --force --deep --sign - "$BUNDLE"
fi
codesign --verify --strict --verbose=2 "$BUNDLE"

ln -s /Applications "$WORK/stage/Applications"

echo "=== Creating compressed UDZO DMG ==="
hdiutil create -volname "Sammly Space ${APP_VERSION}" -srcfolder "$WORK/stage" -ov -format UDZO "$DMG_PATH"

if [[ -n "${MACOS_SIGN_IDENTITY:-}" ]]; then
  codesign --sign "$MACOS_SIGN_IDENTITY" --timestamp "$DMG_PATH"
fi

if [[ -n "${MACOS_NOTARY_PROFILE:-}" ]]; then
  xcrun notarytool submit "$DMG_PATH" --keychain-profile "$MACOS_NOTARY_PROFILE" --wait
  xcrun stapler staple "$DMG_PATH"
  xcrun stapler validate "$DMG_PATH"
  spctl -a -t open --context context:primary-signature -v "$DMG_PATH"
else
  echo "NOTE: Built without Apple notarization (ad-hoc/unsigned community release)." >&2
fi

hdiutil verify "$DMG_PATH"

echo "=== Generating SHA-256 checksums ==="
(
  cd "$DIST_DIR"
  shasum -a 256 "$DMG_NAME" > "${DMG_NAME}.sha256"
  shasum -a 256 "$DMG_NAME" > "SHA256SUMS.txt"
)

echo "=== Release artifacts ready ==="
ls -lh "$DIST_DIR"
cat "$DIST_DIR/SHA256SUMS.txt"

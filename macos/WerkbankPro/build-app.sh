#!/usr/bin/env bash
# Builds dist/WerkbankPro.app, a universal SwiftUI app with Sparkle inside.
# Requires macOS with Xcode command line tools, and Go when SPARKLE_ED_PRIVATE_KEY is set.
set -euo pipefail
cd "$(dirname "$0")/../.."
ROOT=$(pwd)
VERSION=${VERSION:-0.1.0}
# CFBundleVersion: a build number that only goes up (CI run number); Sparkle compares this.
BUILD=${BUILD:-1}
DIST="$ROOT/dist"
APP="$DIST/WerkbankPro.app"
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Swift app (universal)"
( cd macos/WerkbankPro && swift build -c release --product WerkbankPro --arch arm64 --arch x86_64 )
BIN=$(cd macos/WerkbankPro && swift build -c release --product WerkbankPro --arch arm64 --arch x86_64 --show-bin-path)
cp "$BIN/WerkbankPro" "$APP/Contents/MacOS/WerkbankPro"
sed -e "s/__VERSION__/$VERSION/g" -e "s/__BUILD__/$BUILD/g" macos/WerkbankPro/Info.plist > "$APP/Contents/Info.plist"

echo "==> Sparkle.framework"
FW_SRC="$BIN/Sparkle.framework"
if [ ! -d "$FW_SRC" ]; then
  FW_SRC=$(find macos/WerkbankPro/.build -type d -name Sparkle.framework -path "*macos*" | head -1)
fi
test -d "$FW_SRC" || { echo "Sparkle.framework not found in the Swift build"; exit 1; }
mkdir -p "$APP/Contents/Frameworks"
ditto "$FW_SRC" "$APP/Contents/Frameworks/Sparkle.framework"
FW="$APP/Contents/Frameworks/Sparkle.framework"
FWV="$FW/Versions/$(readlink "$FW/Versions/Current")"
# XPC services are only needed by sandboxed apps; WerkbankPro isn't sandboxed.
rm -rf "$FWV/XPCServices" "$FW/XPCServices"

# Auto-update is enabled only in builds that carry the update-signing key.
if [ -n "${SPARKLE_ED_PRIVATE_KEY:-}" ]; then
  PUB=$(go run ./cmd/werkbank-pro-release sparkle-pubkey)
  /usr/libexec/PlistBuddy -c "Add :SUPublicEDKey string $PUB" "$APP/Contents/Info.plist"
  echo "auto-update enabled (SUPublicEDKey $PUB)"
else
  echo "auto-update disabled: no SPARKLE_ED_PRIVATE_KEY"
fi
if [ -d macos/WerkbankPro/icon/AppIcon.iconset ]; then
  iconutil -c icns macos/WerkbankPro/icon/AppIcon.iconset -o "$APP/Contents/Resources/AppIcon.icns"
else
  echo "no macos/WerkbankPro/icon/AppIcon.iconset: building without an icon"
fi

mkdir -p "$APP/Contents/Resources/Fonts"
cp macos/WerkbankPro/Fonts/*.ttf macos/WerkbankPro/Fonts/OFL-*.txt "$APP/Contents/Resources/Fonts/"

echo "==> Sign"
IDENTITY=${CODESIGN_IDENTITY:--}   # "-" = ad-hoc; set to "Developer ID Application: ..." for distribution
OPTS=(--force --timestamp=none --sign "$IDENTITY")
if [ "$IDENTITY" != "-" ]; then OPTS=(--force --options runtime --timestamp --sign "$IDENTITY"); fi
# Inside out: Sparkle's helpers, the framework, then the app.
codesign "${OPTS[@]}" "$FWV/Autoupdate"
codesign "${OPTS[@]}" "$FWV/Updater.app"
codesign "${OPTS[@]}" "$FW"
codesign "${OPTS[@]}" "$APP"
codesign --verify --deep --strict "$APP"

echo "==> Zip"
( cd "$DIST" && ditto -c -k --keepParent WerkbankPro.app "WerkbankPro-$VERSION.zip" )
echo "built $APP and $DIST/WerkbankPro-$VERSION.zip"

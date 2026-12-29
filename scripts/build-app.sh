#!/usr/bin/env bash
# Builds dist/Voicedeck.app.
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${CONFIG:-release}"

swift build -c "$CONFIG" --product Voicedeck
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="dist/Voicedeck.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Voicedeck" "$APP/Contents/MacOS/Voicedeck"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns Resources/ggml-silero-v6.2.0.bin LICENSE THIRD-PARTY-LICENSES.md "$APP/Contents/Resources/"
mkdir -p "$APP/Contents/Frameworks"
ditto "$BIN_DIR/whisper.framework" "$APP/Contents/Frameworks/whisper.framework"
install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/Voicedeck"
SIGN_IDENTITY="${SIGN_IDENTITY:-$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development/ {print $2; exit}' || true)}"
# A stable identity keeps macOS privacy permissions across rebuilds; ad-hoc (-) loses them every build.
SIGN_IDENTITY="${SIGN_IDENTITY:--}"
ENTITLEMENTS="$(mktemp -t voicedeck)"
cp Resources/Voicedeck.entitlements "$ENTITLEMENTS"
# Without a team ID, the hardened runtime refuses to load the bundled whisper.framework.
[[ "$SIGN_IDENTITY" == "-" ]] && plutil -insert 'com\.apple\.security\.cs\.disable-library-validation' -bool true "$ENTITLEMENTS"
codesign --force --options runtime --sign "$SIGN_IDENTITY" "$APP/Contents/Frameworks/whisper.framework"
codesign --force --options runtime --entitlements "$ENTITLEMENTS" --sign "$SIGN_IDENTITY" "$APP"
rm "$ENTITLEMENTS"
echo "Built $APP"

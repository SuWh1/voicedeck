#!/usr/bin/env bash
# Builds Voicedeck, replaces the copy in /Applications (or $DEST).
set -euo pipefail
cd "$(dirname "$0")/.."

DEST="${DEST:-/Applications}"
./scripts/build-app.sh
pkill -x Voicedeck 2>/dev/null || true
sleep 0.5
rm -rf "$DEST/Voicedeck.app"
ditto dist/Voicedeck.app "$DEST/Voicedeck.app"
echo "Installed $DEST/Voicedeck.app"

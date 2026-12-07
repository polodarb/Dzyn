#!/bin/bash
# Builds dist/Dzyn-<version>.dmg for a GitHub release, signed ad hoc, and prints its SHA-256.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
DZYN_SIGN_IDENTITY=- ./scripts/make_app.sh
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)"
DMG="$ROOT/dist/Dzyn-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
ditto "$ROOT/dist/Dzyn.app" "$STAGE/Dzyn.app"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "Dzyn" -srcfolder "$STAGE" -fs APFS -format UDZO "$DMG"
shasum -a 256 "$DMG"

#!/bin/bash
# Builds dist/Dzyn-<version>.zip for a GitHub release, signed ad hoc, and prints its SHA-256.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
DZYN_SIGN_IDENTITY=- ./scripts/make_app.sh
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Resources/Info.plist)"
ZIP="$ROOT/dist/Dzyn-$VERSION.zip"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$ROOT/dist/Dzyn.app" "$ZIP"
shasum -a 256 "$ZIP"

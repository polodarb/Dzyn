#!/bin/bash
# Builds dist/Dzyn.app (release) with the models inside and signs it.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
[ -f Resources/models/en-ru-uk.tzf ] || ./scripts/setup_tinyasr.sh
swift build -c release --product Dzyn
BIN="$(swift build -c release --show-bin-path)"
APP="$ROOT/dist/Dzyn.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources/models"
cp "$BIN/Dzyn" "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
swift scripts/make_icon.swift "$APP/Contents/Resources/Dzyn.icns"
cp Resources/models/en-ru-uk.tzf Resources/models/silero_vad.onnx "$APP/Contents/Resources/models/"
cp LICENSE NOTICE.md "$APP/Contents/Resources/"
# DZYN_SIGN_IDENTITY=- signs ad hoc, as a release must: a development certificate carries its owner's email
IDENTITY="${DZYN_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Apple Development[^"]*\)".*/\1/p' | head -1)}"
if [ "$IDENTITY" = "-" ]; then
  codesign --force --sign - "$APP"
elif [ -n "$IDENTITY" ]; then
  codesign --force --sign "$IDENTITY" "$APP"
else
  echo "No Apple Development identity: signing ad hoc, macOS will ask for permissions again after every rebuild." >&2
  codesign --force --sign - "$APP"
fi
echo "$APP"

#!/bin/bash
# Fetches tinyasr at the pinned commit, applies Dzyn's patch, builds the static library and unpacks the models. Safe to re-run.
set -euo pipefail
COMMIT=bcf0eb100590d737f07952736d9391fa18d88c49
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SRC="$ROOT/vendor/tinyasr"
export PATH="/opt/homebrew/opt/rustup/bin:$HOME/.cargo/bin:$PATH"
export MACOSX_DEPLOYMENT_TARGET=15.0
command -v cargo >/dev/null || { echo "cargo not found: install Rust (https://rustup.rs)" >&2; exit 1; }

if [ ! -d "$SRC/.git" ]; then
  git init -q "$SRC"
  git -C "$SRC" remote add origin https://github.com/dkaraush/tinyasr
fi
if [ "$(git -C "$SRC" rev-parse -q --verify HEAD || true)" != "$COMMIT" ]; then
  git -C "$SRC" fetch -q --depth 1 origin "$COMMIT"
  git -C "$SRC" checkout -q --detach "$COMMIT"
fi
# Dzyn's changes on top of the pinned commit (see NOTICE.md); the checkout belongs to this script
git -C "$SRC" reset -q --hard "$COMMIT"
git -C "$SRC" clean -qfd -- src
git -C "$SRC" apply "$ROOT/scripts/tinyasr-language.patch"
(cd "$SRC" && cargo build --release --features c-api)

mkdir -p "$ROOT/vendor/lib" "$ROOT/Resources/models"
cp "$SRC/target/release/libtinyasr.a" "$ROOT/vendor/lib/"
cp "$SRC/include/tinyasr.h" "$ROOT/Sources/CTinyASR/"
gunzip -c "$SRC/models/en-ru-uk.tzf.gz" > "$ROOT/Resources/models/en-ru-uk.tzf"
gunzip -c "$SRC/models/silero_vad.onnx.gz" > "$ROOT/Resources/models/silero_vad.onnx"
echo "tinyasr ready"

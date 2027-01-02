#!/usr/bin/env bash
set -euo pipefail
# Explicit opt-in; no model is downloaded and no audio is transmitted.
PIN=82df8aaa266baacd80f54f80459028dd24e55b31
DEST="$HOME/Library/Application Support/Athena/TinyASR"
command -v cargo >/dev/null || { echo "Install Rust using rustup first."; exit 1; }
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
git init -q "$STAGE/source"
git -C "$STAGE/source" remote add origin https://github.com/dkaraush/tinyasr.git
git -C "$STAGE/source" fetch --depth 1 origin "$PIN"
git -C "$STAGE/source" checkout --detach FETCH_HEAD
test "$(git -C "$STAGE/source" rev-parse HEAD)" = "$PIN"
(cd "$STAGE/source" && cargo rustc --release --lib --features c-api --crate-type cdylib)
mkdir -p "$DEST"
install -m 755 "$STAGE/source/target/release/libtinyasr.dylib" "$DEST/libtinyasr.dylib"
cp "$STAGE/source/LICENSE" "$DEST/LICENSE"
echo "Place the uncompressed language model as en.tzf, hi.tzf or fr.tzf and silero_vad.onnx in $DEST. Then select TinyASR under Voice."

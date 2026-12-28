#!/bin/bash
set -euo pipefail
# Quit Athena first. Never touches chat databases or model files.
APP="$HOME/Desktop/Athena.app"
BASE="$HOME/Documents/Athena Local AI"
PIN=a19f8b46e6c4fc1713217bcc3bc866acff823677
SHA=b02e52c1029a9d91934b314ea5101798297b88fafadd3186a20a9741d73c6f9b
if [[ "$(uname -s)" != Darwin || ! -d "$APP/Contents/Resources" || ! -f "$APP/Contents/Resources/Athena.v8.2.py" ]]; then
  echo "Expected existing macOS Desktop Athena.app not found; no changes made." >&2; exit 1
fi
if pgrep -f -x "$APP/Contents/MacOS/Athena" >/dev/null 2>&1; then
  echo "Quit Athena with Command+Q, then run again." >&2; exit 1
fi
mkdir -p "$BASE/Backups"
TEMP="$(mktemp "$BASE/.Athena-v12.XXXXXXXX")"
trap 'rm -f "$TEMP"' EXIT
curl -fL --retry 2 "https://raw.githubusercontent.com/akginvictus/Athena-ui-AI/$PIN/Athena.v12.py" -o "$TEMP"
ACTUAL="$(shasum -a 256 "$TEMP" | awk '{print $1}')"
[[ "$ACTUAL" == "$SHA" ]] || { echo "Checksum mismatch; no changes made." >&2; exit 1; }
python3 -B "$TEMP" --self-test
BACKUP="$BASE/Backups/Athena-before-v12-$(date +%Y%m%d-%H%M%S).app"
ditto "$APP" "$BACKUP"
cp "$TEMP" "$BASE/Athena.v12.py"
cp "$TEMP" "$APP/Contents/Resources/Athena.v8.2.py"
if ! codesign --force --deep --sign - "$APP" || ! codesign --verify --deep --strict "$APP"; then
  cp "$BACKUP/Contents/Resources/Athena.v8.2.py" "$APP/Contents/Resources/Athena.v8.2.py"
  codesign --force --deep --sign - "$APP" || true
  echo "Signing failed; previous engine restored. Backup: $BACKUP" >&2
  exit 1
fi
echo "Athena v12 installed. Backup: $BACKUP"
open "$APP"

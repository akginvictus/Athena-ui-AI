#!/bin/bash
set -euo pipefail
# Quit Athena first. Never modify conversations, indexes or models.
APP="$HOME/Desktop/Athena.app"
BASE="$HOME/Documents/Athena Local AI"
PIN="${1:?Supply the release commit SHA}"
[[ "$PIN" =~ ^[0-9a-f]{40}$ ]] || { echo "Invalid commit pin" >&2; exit 1; }
[[ "$(uname -s)" == Darwin && -f "$APP/Contents/Resources/Athena.v8.2.py" && -f "$APP/Contents/Resources/desktop.py" ]] || { echo "Existing Desktop Athena.app not found; no changes made." >&2; exit 1; }
if pgrep -f -x "$APP/Contents/MacOS/Athena" >/dev/null 2>&1; then
  echo "Quit Athena with Command+Q, then run again." >&2; exit 1
fi
mkdir -p "$BASE/Backups" "$BASE/athena-mobile/gateway"
STAGE="$(mktemp -d "$BASE/.Athena-v12.6.XXXXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
URL="https://raw.githubusercontent.com/akginvictus/Athena-ui-AI/$PIN"
curl -fL --retry 2 "$URL/Athena.v12.6.py" -o "$STAGE/Athena.v12.6.py"
curl -fL --retry 2 "$URL/athena-mobile/gateway/mobile_gateway.py" -o "$STAGE/mobile_gateway.py"
(cd "$STAGE" && shasum -a 256 -c <<'CHECKSUM'
968890574a784aeb377b6a906e9f399ca4a93ceae36e0c3c7f7e697ec3048d17  Athena.v12.6.py
1d85e4e75e301c4ffef071380b3faa6bfb440f26f888641328b1f30bb033df5f  mobile_gateway.py
CHECKSUM
)
python3 -B "$STAGE/Athena.v12.6.py" --self-test
python3 -B - "$APP/Contents/Resources/desktop.py" "$STAGE/desktop.py" <<'PY'
import sys
from pathlib import Path
src,dst=map(Path,sys.argv[1:])
s=src.read_text()
# Legacy AppKit bridge did not start or close the knowledge worker.
if 'srv.knowledge.start()' not in s:
    anchor='        srv.profile_root = app.ROOT\n'
    if s.count(anchor)!=1 or s.count('            srv.shutdown()\n')!=1:
        raise SystemExit('Unknown native launcher layout; no application changes made.')
    s=s.replace(anchor,anchor+'        srv.knowledge = app.AthenaNext(srv.profile_root)\n        srv.knowledge.start()\n',1)
if 'srv.knowledge.close()' not in s:
    anchor='            srv.shutdown()\n'
    if s.count(anchor)!=1:raise SystemExit('Unknown native shutdown; no application changes made.')
    s=s.replace(anchor,anchor+'            srv.knowledge.close()\n',1)
compile(s,str(dst),'exec')
dst.write_text(s)
PY
BACKUP="$BASE/Backups/Athena-before-v12.6-$(date +%Y%m%d-%H%M%S).app"
ditto "$APP" "$BACKUP"
rollback(){
  cp "$BACKUP/Contents/Resources/Athena.v8.2.py" "$APP/Contents/Resources/Athena.v8.2.py"
  cp "$BACKUP/Contents/Resources/desktop.py" "$APP/Contents/Resources/desktop.py"
  codesign --force --deep --sign - "$APP" || true
  echo "Update failed; previous app resources restored. Backup: $BACKUP" >&2
}
if ! cp "$STAGE/Athena.v12.6.py" "$APP/Contents/Resources/Athena.v8.2.py" ||
   ! cp "$STAGE/desktop.py" "$APP/Contents/Resources/desktop.py" ||
   ! codesign --force --deep --sign - "$APP" ||
   ! codesign --verify --deep --strict "$APP"; then rollback; exit 1; fi
cp "$STAGE/Athena.v12.6.py" "$BASE/Athena.v12.6.py"
cp "$STAGE/mobile_gateway.py" "$BASE/athena-mobile/gateway/mobile_gateway.py"
echo "Athena v12.6 installed. Backup: $BACKUP"
open "$APP"

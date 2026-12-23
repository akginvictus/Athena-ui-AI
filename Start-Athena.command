#!/bin/sh
# Start Athena alongside an existing Ollama installation. No elevated access.
set -eu
cd -P "$(dirname "$0")"
if ! command -v python3 >/dev/null 2>&1; then
    printf '%s\n' 'Athena needs Python 3.11 or newer. See the included guide.'
    exit 1
fi
if [ "$(uname -s)" = Darwin ] && [ -d /Applications/Ollama.app ]; then
    /usr/bin/open -g -a Ollama || printf '%s\n' 'Open Ollama, then choose Reconnect.'
fi
exec python3 "./Athena.v8.2.py" "$@"

#!/bin/bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
/usr/bin/make -s -C "$root" app
if [[ $# -eq 0 ]]; then
    exec /usr/bin/open "$root/build/HelioSaver.app"
fi
# Keep the caller's working directory for relative input and output paths.
exec "$root/build/HelioSaver.app/Contents/MacOS/HelioSaver" --build "$@"

#!/bin/bash
# Prefer the selected Xcode and honor a caller-supplied DEVELOPER_DIR.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ -z "${DEVELOPER_DIR:-}" && ! -x "$(xcode-select -p)/usr/bin/xcodebuild" ]]; then
    for location in /Applications "$HOME/Applications" "$HOME/Downloads"; do
        if [[ -x "$location/Xcode.app/Contents/Developer/usr/bin/xcodebuild" ]]; then
            export DEVELOPER_DIR="$location/Xcode.app/Contents/Developer"
            break
        fi
    done
fi
exec /usr/bin/xcodebuild -quiet -project HelioSaver.xcodeproj -destination 'platform=macOS' "$@"

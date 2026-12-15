#!/bin/bash
# Run in an isolated output directory. No installation or user defaults changes.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/heliosaver-test.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
xcrun swift examples/MakeWallpaper.swift "$work/inputs"
for input in "Ridge" "Ridge Solar"; do
    name="$input $RANDOM"
    ./HelioSaver.command "$work/inputs/$input.heic" "$name" "$work/savers"
    bundle="$work/savers/$name.saver"
    codesign --verify --deep --strict "$bundle"
    cmp "$work/inputs/$input.heic" "$bundle/Contents/Resources/Wallpaper.heic"
    if [[ "$input" == "Ridge" ]]; then
        test ! -d "$bundle/Contents/Helpers"
        test ! -d "$bundle/Contents/Frameworks"
    else
        test -x "$bundle/Contents/Helpers/HelioLocation.app/Contents/MacOS/HelioLocation"
        test -s "$bundle/Contents/Resources/Hangzhou.plist"
    fi
done

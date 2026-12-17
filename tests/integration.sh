#!/bin/bash
# Run in an isolated output directory. No installation or user defaults changes.
set -euo pipefail
cd "$(dirname "$0")/.."
work="$(mktemp -d "${TMPDIR:-/tmp}/heliosaver-test.XXXXXXXX")"
trap 'rm -rf "$work"' EXIT
app="${1:-$PWD/build/HelioSaver.app}"
xcrun swiftc examples/MakeWallpaper.swift -o "$work/fixtures"
"$work/fixtures" "$work/inputs"
xcrun clang -O2 -fobjc-arc -I ScreenSaver -framework ScreenSaver -framework Cocoa tests/Verify.m -o "$work/verify"
for input in "Ridge" "Ridge Solar" "Sydney-Opera-House" "Leifeng-Pagoda"; do
    name="$input $RANDOM"
    image="$work/inputs/$input.heic"
    if [[ ! -e "$image" ]]; then image="wallpapers/$input.heic"; fi
    "$app/Contents/MacOS/HelioSaver" --build "$image" "$name" "$work/savers"
    bundle="$work/savers/$name.saver"
    codesign --verify --deep --strict "$bundle"
    cmp "$image" "$bundle/Contents/Resources/Wallpaper.heic"
    if [[ "$input" == "Ridge" ]]; then
        test ! -d "$bundle/Contents/Helpers"
        test ! -f "$bundle/Contents/Frameworks/libHelioSolar.dylib"
    else
        test -x "$bundle/Contents/Helpers/HelioLocation.app/Contents/MacOS/HelioLocation"
        test -s "$bundle/Contents/Resources/Hangzhou.plist"
    fi
    if [[ "$input" == "Ridge Solar" ]]; then three="$bundle"; fi
    if [[ "$input" == "Sydney-Opera-House" ]]; then first="$bundle"; fi
    if [[ "$input" == "Leifeng-Pagoda" ]]; then
        "$work/verify" "$bundle" "$first" "$three"
    else
        "$work/verify" "$bundle"
    fi
done

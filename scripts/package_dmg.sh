#!/bin/bash
# Build the Finder layout on the image itself so the background alias survives conversion.
set -euo pipefail
cd "$(dirname "$0")/.."
app="build/HelioSaver.app"
version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Contents/Info.plist")"
name="HelioSaver-$version-$(uname -m).dmg"
mkdir -p dist
work="$(mktemp -d "dist/.package-XXXXXXXX")"
volume=""
cleanup() {
    if [[ -n "$volume" ]]; then
        hdiutil detach -quiet "$volume" || { echo "Could not detach $volume" >&2; return 1; }
    fi
    rm -rf "$work"
}
trap cleanup EXIT

xcrun clang -O2 -fobjc-arc -framework AppKit -framework CoreServices \
    scripts/dmg/FinderLayout.m scripts/dmg/Landscape.m -o "$work/layout"
size_kb="$(du -sk "$app" | cut -f1)"
hdiutil create -quiet -volname HelioSaver -fs HFS+ -size "$((size_kb / 1024 + 48))m" "$work/writable.dmg"
hdiutil attach -nobrowse -noautoopen -plist "$work/writable.dmg" > "$work/volume.plist"
volume="$(/usr/bin/python3 - "$work/volume.plist" <<'PY'
import plistlib, sys
with open(sys.argv[1], "rb") as stream:
    parts = plistlib.load(stream)["system-entities"]
print(next(p["mount-point"] for p in parts if "mount-point" in p))
PY
)"
[[ "$volume" == /Volumes/* && -d "$volume" ]] || exit 1
ditto "$app" "$volume/HelioSaver.app"
codesign --verify --deep --strict "$volume/HelioSaver.app"
ln -s /Applications "$volume/Applications"
mkdir "$volume/.background"
"$work/layout" "$volume"
cp "$app/Contents/Resources/HelioSaver.icns" "$volume/.VolumeIcon.icns"
xcrun SetFile -a C "$volume"
hdiutil detach -quiet "$volume"
volume=""
hdiutil convert -quiet -format UDZO -o "$work/$name" "$work/writable.dmg"
hdiutil verify -quiet "$work/$name"
mv -f "$work/$name" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
echo "dist/$name"

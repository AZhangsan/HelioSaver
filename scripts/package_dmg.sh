#!/bin/bash
# Build the Finder layout on the mounted volume to preserve the background alias.
set -euo pipefail
cd "$(dirname "$0")/.."
products="${1:-$PWD/build}"
app="$products/HelioSaver.app"
version="$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")"
build="$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")"
archs="$(lipo -archs "$app/Contents/MacOS/HelioSaver")"
name="HelioSaver-$version-build$build-${archs// /-}.dmg"
mkdir -p dist
work="$(mktemp -d "$PWD/dist/.package-XXXXXXXX")"
volume="$work/HelioSaver"
mounted=false
cleanup() {
    if [[ "$mounted" = true ]]; then
        hdiutil detach -quiet "$volume" || { echo "Could not detach $volume" >&2; return 1; }
    fi
    rm -rf "$work"
}
trap cleanup EXIT
codesign --verify --deep --strict "$app"
size_kb="$(du -sk "$app" | cut -f1)"
hdiutil create -quiet -volname HelioSaver -fs HFS+ -size "$((size_kb / 1024 + 48))m" "$work/writable.dmg"
hdiutil attach -quiet -nobrowse -noautoopen -mountpoint "$volume" "$work/writable.dmg"
mounted=true
ditto "$app" "$volume/HelioSaver.app"
codesign --verify --deep --strict "$volume/HelioSaver.app"
ln -s /Applications "$volume/Applications"
mkdir "$volume/.background"
"$products/DMGLayout" "$volume"
cp "$app/Contents/Resources/HelioSaver.icns" "$volume/.VolumeIcon.icns"
xcrun SetFile -a C "$volume"
hdiutil detach -quiet "$volume"
mounted=false
hdiutil convert -quiet -format UDZO -o "$work/$name" "$work/writable.dmg"
hdiutil verify -quiet "$work/$name"
(cd "$work" && shasum -a 256 "$name" > "$name.sha256")
mv -f "$work/$name" "$work/$name.sha256" dist/
echo "DMG  $PWD/dist/$name"

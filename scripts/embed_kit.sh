#!/bin/bash
# Xcode signs the containing app after this build phase.
set -euo pipefail
cd "$SRCROOT"
resources="$TARGET_BUILD_DIR/$UNLOCALIZED_RESOURCES_FOLDER_PATH"
helpers="$TARGET_BUILD_DIR/$CONTENTS_FOLDER_PATH/Helpers"
kit="$resources/Kit"
mkdir -p "$kit" "$helpers" "$resources/Examples"

cp "$BUILT_PRODUCTS_DIR/HelioCalendar" "$helpers/"
cp "$BUILT_PRODUCTS_DIR/SaverEntry.bundle/Contents/MacOS/SaverEntry" "$kit/SaverEntry"
# The plug-in entry will be signed again with the exported wallpaper's own Info.plist.
codesign --force --sign - --timestamp=none "$kit/SaverEntry"
for component in libHelioRenderer.dylib libHelioSolar.dylib HelioLocation; do
    cp "$BUILT_PRODUCTS_DIR/$component" "$kit/"
done
for component in "$helpers/HelioCalendar" "$kit/SaverEntry" "$kit/"*.dylib "$kit/HelioLocation"; do
    /usr/bin/codesign --verify --strict "$component"
done

cp LICENSE "$resources/"
for name in Leifeng-Pagoda Sydney-Opera-House Louvre-Pyramid; do
    cp "wallpapers/$name.heic" "$resources/Examples/"
done
for lang in en zh-Hans; do
    mkdir -p "$resources/$lang.lproj" "$kit/LocationStrings/$lang.lproj" "$kit/SaverStrings/$lang.lproj"
    cp "MacApp/Resources/$lang.lproj/Localizable.strings" "$resources/$lang.lproj/"
    cp "LocationHelper/Resources/$lang.lproj/"*.strings "$kit/LocationStrings/$lang.lproj/"
    cp "ScreenSaver/Resources/$lang.lproj/Localizable.strings" "$kit/SaverStrings/$lang.lproj/"
done
cp ScreenSaver/Info.plist "$kit/SaverInfo.plist"
cp LocationHelper/Info.plist "$kit/LocationInfo.plist"
for template in "$kit/SaverInfo.plist" "$kit/LocationInfo.plist"; do
    plutil -insert CFBundleVersion -string "$CURRENT_PROJECT_VERSION" "$template"
    plutil -insert CFBundleShortVersionString -string "$MARKETING_VERSION" "$template"
    plutil -insert LSMinimumSystemVersion -string "$MACOSX_DEPLOYMENT_TARGET" "$template"
done
plutil -insert HSRendererClass -string "$RENDERER_MODULE.SaverView" "$kit/SaverInfo.plist"
plutil -insert HSSolarClass -string "$SOLAR_MODULE.SolarEngine" "$kit/SaverInfo.plist"

icons="$TARGET_TEMP_DIR/HelioSaver.iconset"
mkdir -p "$icons"
"$BUILT_PRODUCTS_DIR/DrawIcon" "$icons"
iconutil -c icns "$icons" -o "$resources/HelioSaver.icns"

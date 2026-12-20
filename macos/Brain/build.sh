#!/bin/sh
set -eu
cd "$(dirname "$0")"
dist="$(cd ../.. && pwd)/dist"
mkdir -p "$dist"
work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
stage="$work/image"
app="$stage/KOBO Brain.app"
res="$app/Contents/Resources"
mkdir -p "$app/Contents/MacOS" "$res/Web" "$work/KOBO.iconset"
cp Info.plist "$app/Contents/"
plutil -lint Info.plist
node bundle.mjs "$res/Web"
cp ../../LICENSE "$res/LICENSE.txt"
for size in 16 32 128; do
    cp "../../extension/icons/icon-$size.png" "$work/KOBO.iconset/icon_${size}x${size}.png"
done
cp ../../extension/icons/icon-32.png "$work/KOBO.iconset/icon_16x16@2x.png"
iconutil -c icns "$work/KOBO.iconset" -o "$res/KOBO.icns"
exe="$app/Contents/MacOS/KOBOBrain"
xcrun swiftc -target arm64-apple-macosx15.0 -O main.swift Store.swift Checks.swift IPC.swift Server.swift Pairing.swift Drive.swift EdgeWidget.swift -o "$exe"
xcrun swiftc -target arm64-apple-macosx15.0 -O Host.swift IPC.swift -o "$app/Contents/MacOS/KOBOHost"
# SIGN_IDENTITY set (Developer ID Application) = distributable, hardened runtime for notarization.
# Unset = ad hoc signature for local builds, as before.
identity="${SIGN_IDENTITY:--}"
if [ "$identity" = "-" ]; then
    codesign --force --sign - "$app/Contents/MacOS/KOBOHost"
    codesign --force --sign - "$app"
else
    codesign --force --options runtime --timestamp --sign "$identity" "$app/Contents/MacOS/KOBOHost"
    codesign --force --options runtime --timestamp --sign "$identity" "$app"
fi
codesign --verify --strict "$app"
"$exe" --self-test "$@"
ln -s /Applications "$stage/Applications"
version=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)
dmg="KOBO-Brain-$version${DMG_SUFFIX:-}-arm64.dmg"
hdiutil create -quiet -volname "KOBO Brain Beta" -srcfolder "$stage" -fs HFS+ -format UDZO "$work/$dmg"
# An ad hoc signed DMG is blocked by Gatekeeper on macOS 15 when opened, so the
# DMG is only signed with a real Developer ID (needed for notarization).
if [ "$identity" != "-" ]; then
    codesign --force --timestamp --sign "$identity" "$work/$dmg"
fi
hdiutil verify -quiet "$work/$dmg"
cp "$work/$dmg" "$dist/$dmg"
echo "$dist/$dmg"

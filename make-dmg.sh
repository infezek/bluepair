#!/bin/bash
# Build BluePair.app and package it into build/BluePair-<version>.dmg (drag-to-Applications layout).
set -euo pipefail
cd "$(dirname "$0")"

LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

./build.sh

APP=build/stage.noindex/BluePair.app
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
STAGE=build/stage.noindex/dmg
DMG=build/BluePair-$VERSION.dmg

rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
mv "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"

hdiutil create -volname "BluePair $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG"
"$LSREG" -u "$STAGE/BluePair.app" 2>/dev/null || true
rm -rf build/stage.noindex
shasum -a 256 "$DMG" | sed 's|build/||' > "$DMG.sha256"
echo "DMG: $(pwd)/$DMG"

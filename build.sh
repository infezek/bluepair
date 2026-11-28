#!/bin/bash
# Build BluePair.app into build/stage.noindex (".noindex" keeps Spotlight/Launchpad from listing it).
# Env: APP_VERSION / APP_BUILD override the bundle version (used by the release pipeline).
# Pass --install to copy it to /Applications, launch it, and remove the build copy.
set -euo pipefail
cd "$(dirname "$0")"

LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

swift build -c release

APP=build/stage.noindex/BluePair.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/BluePair "$APP/Contents/MacOS/BluePair"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/*.lproj "$APP/Contents/Resources/"
# CI (or a manual release) can stamp the version into the built app without touching the source plist.
if [[ -n "${APP_VERSION:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$APP/Contents/Info.plist"
fi
if [[ -n "${APP_BUILD:-}" ]]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $APP_BUILD" "$APP/Contents/Info.plist"
fi
# Prefer a real signing identity: macOS ties Bluetooth/Accessibility permissions to the signature,
# and an ad-hoc signature changes on every build (permissions would need re-granting each time).
IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development|Developer ID Application/{print $2; exit}' || true)
codesign --force --sign "${IDENTITY:--}" "$APP"
echo "Signed with: ${IDENTITY:-ad-hoc}"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
    pkill -x BluePair 2>/dev/null || true
    rm -rf /Applications/BluePair.app
    cp -R "$APP" /Applications/BluePair.app
    "$LSREG" -u "$APP" 2>/dev/null || true
    rm -rf "$APP"
    open /Applications/BluePair.app
    echo "Installed /Applications/BluePair.app"
fi

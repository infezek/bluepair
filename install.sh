#!/bin/bash
# One-line installer / updater for BluePair:
#   curl -fsSL https://raw.githubusercontent.com/infezek/bluepair/main/install.sh | bash
# Optional: pass a version to install a specific release, e.g. `bash -s -- 1.0.0`.
set -euo pipefail

REPO=infezek/bluepair
APP=/Applications/BluePair.app
VERSION=${1:-}

if [[ "$(uname)" != "Darwin" ]]; then
    echo "BluePair só roda no macOS." >&2; exit 1
fi
MAJOR=$(sw_vers -productVersion | cut -d. -f1)
if (( MAJOR < 14 )); then
    echo "BluePair requer macOS 14 ou mais novo (você tem $(sw_vers -productVersion))." >&2; exit 1
fi

if [[ -z "$VERSION" ]]; then
    API=https://api.github.com/repos/$REPO/releases/latest
else
    API=https://api.github.com/repos/$REPO/releases/tags/v${VERSION#v}
fi
DMG_URL=$(curl -fsSL "$API" | grep -Eo '"browser_download_url": *"[^"]+\.dmg"' | head -1 | sed -E 's/.*"(https[^"]+)"/\1/')
if [[ -z "$DMG_URL" ]]; then
    echo "Não encontrei o .dmg da release em $API" >&2; exit 1
fi
NAME=$(basename "$DMG_URL")

TMP=$(mktemp -d)
MNT=""
cleanup() {
    [[ -n "$MNT" ]] && hdiutil detach "$MNT" -quiet 2>/dev/null || true
    rm -rf "$TMP"
}
trap cleanup EXIT

echo "→ Baixando $NAME"
curl -fL --progress-bar -o "$TMP/$NAME" "$DMG_URL"
curl -fsSL -o "$TMP/$NAME.sha256" "$DMG_URL.sha256"
(cd "$TMP" && shasum -a 256 -c "$NAME.sha256" >/dev/null) || { echo "Checksum inválido, abortando." >&2; exit 1; }
echo "→ Checksum OK"

MNT=$(hdiutil attach -nobrowse -readonly -noautoopen "$TMP/$NAME" | tail -1 | cut -f3)

if pgrep -x BluePair >/dev/null; then
    echo "→ Fechando BluePair em execução"
    pkill -x BluePair || true
    sleep 1
fi

echo "→ Instalando em $APP"
SUDO=""
[[ -w /Applications ]] || SUDO=sudo
$SUDO rm -rf "$APP"
$SUDO cp -R "$MNT/BluePair.app" "$APP"
$SUDO xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

open "$APP"
echo "✓ BluePair $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist") instalado. Procure o ícone de antena na barra de menus."

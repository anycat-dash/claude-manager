#!/usr/bin/env bash
set -euo pipefail

# Build ClaudeManager and assemble a launchable .app bundle (no Xcode required).

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="ClaudeManager"
CONFIG="${1:-release}"
BUILD_DIR="$ROOT/.build/$CONFIG"
APP_DIR="$ROOT/$APP_NAME.app"

FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip"
FONT_DEST="$ROOT/Resources/Fonts/JetBrainsMonoNerdFont-Regular.ttf"

echo "==> Ensuring Nerd Font is present"
if [[ ! -f "$FONT_DEST" ]]; then
    mkdir -p "$ROOT/Resources/Fonts"
    TMP="$(mktemp -d)"
    echo "    downloading JetBrainsMono Nerd Font..."
    curl -fsSL "$FONT_URL" -o "$TMP/JetBrainsMono.zip"
    unzip -oq "$TMP/JetBrainsMono.zip" -d "$TMP/jbm"
    # Prefer the non-mono "Regular" face for proper double-width glyph handling.
    SRC="$(find "$TMP/jbm" -iname 'JetBrainsMonoNerdFont-Regular.ttf' | head -1)"
    if [[ -z "$SRC" ]]; then
        SRC="$(find "$TMP/jbm" -iname '*Regular.ttf' | head -1)"
    fi
    cp "$SRC" "$FONT_DEST"
    rm -rf "$TMP"
    echo "    saved $FONT_DEST"
else
    echo "    already present"
fi

echo "==> Building ($CONFIG)"
swift build -c "$CONFIG"

echo "==> Assembling $APP_NAME.app"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BUILD_DIR/$APP_NAME" "$APP_DIR/Contents/MacOS/$APP_NAME"
cp "$ROOT/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
cp "$FONT_DEST" "$APP_DIR/Contents/Resources/"

echo "==> Done: $APP_DIR"
echo "    run with: open \"$APP_DIR\""

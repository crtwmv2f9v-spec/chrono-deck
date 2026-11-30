#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_BUNDLE="${CHRONODECK_APP_BUNDLE:-$HOME/Applications/ChronoDeck.app}"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"
ICONSET_DIR="$PROJECT_DIR/build/AppIcon.iconset"
PREVIEW_DIR="$PROJECT_DIR/build/previews"

mkdir -p "$PROJECT_DIR/build" "$MACOS_DIR" "$RES_DIR" "$PREVIEW_DIR"

SDK_PATH="/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk"
if [ ! -d "$SDK_PATH" ]; then
    SDK_PATH="$(xcrun --show-sdk-path)"
fi

echo "[1/5] Compiling ChronoDeck native Apple Silicon binary..."
swiftc \
    -O \
    -swift-version 5 \
    -target arm64-apple-macosx15.0 \
    -sdk "$SDK_PATH" \
    "$PROJECT_DIR"/Sources/*.swift \
    -o "$MACOS_DIR/ChronoDeck"

cp "$PROJECT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"

echo "[2/5] Running automated unit & state-machine self-tests..."
"$MACOS_DIR/ChronoDeck" --self-test

echo "[3/5] Rendering 1024x1024 Retina Horological AppIcon.icns..."
"$MACOS_DIR/ChronoDeck" --generate-iconset "$ICONSET_DIR"
iconutil -c icns "$ICONSET_DIR" -o "$RES_DIR/AppIcon.icns"

echo "[4/5] Exporting Retina UI snapshots for visual QA..."
"$MACOS_DIR/ChronoDeck" --export-previews "$PREVIEW_DIR"

echo "[5/5] Ad-hoc signing ChronoDeck.app bundle..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "Build & QA export complete: $APP_BUNDLE"
ls -lh "$MACOS_DIR/ChronoDeck" "$RES_DIR/AppIcon.icns" "$PREVIEW_DIR"/*.png

#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Mark"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
CONTENTS="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS/MacOS"
RESOURCES_DIR="$CONTENTS/Resources"
ICONSET_DIR="$ROOT_DIR/.build/AppIcon.iconset"

echo "==> 1. Building web editor bundle..."
(cd "$ROOT_DIR/web" && npm run build)

echo "==> 2. Building native Swift release binary..."
(cd "$ROOT_DIR" && swift build -c release -Xswiftc -debug-prefix-map -Xswiftc "$ROOT_DIR=.")

echo "==> 3. Generating AppIcon.icns..."
rm -rf "$ICONSET_DIR"
swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"

echo "==> 4. Packaging $APP_NAME.app..."
rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR/editor"

cp "$ROOT_DIR/.build/release/Mark" "$MACOS_DIR/Mark"
strip -x "$MACOS_DIR/Mark"
chmod +x "$MACOS_DIR/Mark"
cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS/Info.plist"
cp -R "$ROOT_DIR/web/dist/." "$RESOURCES_DIR/editor/"
iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "==> 5. Ad-hoc signing $APP_NAME.app..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Done! Bundle size:"
du -sh "$APP_BUNDLE"

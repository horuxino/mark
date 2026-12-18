#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT_DIR="$PWD"
APP_BUNDLE="$ROOT_DIR/dist/MarkTilo.app"
CONTENTS="$APP_BUNDLE/Contents"
RESOURCES="$CONTENTS/Resources"
BINARY="$CONTENTS/MacOS/MarkTilo"
ICONSET="$ROOT_DIR/.build/MarkTilo.iconset"

mkdir -p "$CONTENTS/MacOS" "$RESOURCES/editor"
(cd web && npm run build -- --outDir "$RESOURCES/editor")
swift build -c release -Xswiftc -debug-prefix-map -Xswiftc "$ROOT_DIR=."
swift scripts/generate_icon.swift "$ICONSET"
iconutil -c icns "$ICONSET" -o "$RESOURCES/AppIcon.icns"

cp .build/release/MarkTilo "$BINARY"
strip -x "$BINARY"
chmod +x "$BINARY"
cp Resources/Info.plist "$CONTENTS/Info.plist"
node scripts/licenses.mjs > "$RESOURCES/Licencias.txt"
codesign --force --sign - --options runtime --entitlements Resources/MarkTilo.entitlements "$APP_BUNDLE"
codesign --verify --deep --strict "$APP_BUNDLE"
BYTES=$(find "$APP_BUNDLE" -type f -exec stat -f '%z' {} + | awk '{n += $1} END {print n}')
echo "MarkTilo.app ocupa $BYTES bytes"
if (( BYTES >= 2000000 )); then
    echo "La aplicación debe ocupar menos de 2 MB" >&2
    exit 1
fi

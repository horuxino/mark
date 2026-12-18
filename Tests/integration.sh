#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
node --test Tests/editor.mjs
APP="$(mktemp -d .build/test.XXXXXX)/Pruebas.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp -R dist/MarkTilo.app/Contents/Resources/editor "$APP/Contents/Resources/"
cp Resources/Info.plist "$APP/Contents/"
plutil -replace CFBundleIdentifier -string app.markeditor.marktilo.tests "$APP/Contents/Info.plist"
swiftc -target arm64-apple-macosx14.0 -parse-as-library Sources/Mark/[A-Z]*.swift Tests/Integration.swift -o "$APP/Contents/MacOS/MarkTilo"
codesign --force --sign - --options runtime --entitlements Resources/MarkTilo.entitlements "$APP"
"$APP/Contents/MacOS/MarkTilo"

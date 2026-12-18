#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."
./scripts/build_app.sh
VERSION=$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)
DMG="dist/MarkTilo-$VERSION.dmg"
STAGE=$(mktemp -d .build/dmg.XXXXXX)
ditto --noextattr --norsrc dist/MarkTilo.app "$STAGE/MarkTilo.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname MarkTilo -srcfolder "$STAGE" -fs HFS+ -format UDZO "$DMG"
hdiutil verify "$DMG"
shasum -a 256 "$DMG"

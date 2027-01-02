#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="dist/DSH Pet.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
python3 tools/gen_sprites.py ../dsh-pet/legacy/client.js "$APP/Contents/Resources/sprites.json"
ARCH="$(uname -m)"
swiftc -O -swift-version 5 -target "$ARCH-apple-macos13.0" -framework Cocoa Sources/*.swift -o "$APP/Contents/MacOS/Pet"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "built: $APP"

#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="dist/DSH Pet.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
python3 tools/gen_sprites.py ../dsh-pet/legacy/client.js "$APP/Contents/Resources/sprites.json"
swiftc -O -swift-version 5 -framework Cocoa Sources/main.swift -o "$APP/Contents/MacOS/Pet"
cp Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "built: $APP"

#!/bin/bash
# Construye TouchBar AI Pets.app (con icono) desde las fuentes Swift, sin Xcode.
set -e
cd "$(dirname "$0")"
APP="TouchBar AI Pets.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
ICONSET="AppIcon.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
for sz in 16 32 128 256 512; do
  sips -z $sz $sz AppIcon-1024.png --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
  sips -z $((sz*2)) $((sz*2)) AppIcon-1024.png --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"
swiftc -O -o "$APP/Contents/MacOS/TouchBarAIPets" Sources/main.swift Sources/Mascot.swift
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "Listo: $APP"

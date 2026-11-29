#!/bin/bash
# Construye TouchBar AI Pets.app (con icono) desde las fuentes Swift, sin Xcode.
set -e
cd "/Users/sakamoto/Desktop/Muse archivos/touchbar-ai-pets"
APP="TouchBar AI Pets.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
# Icono: generar .icns desde el PNG 1024
ICONSET="AppIcon.iconset"
rm -rf "$ICONSET"; mkdir -p "$ICONSET"
for sz in 16 32 128 256 512; do
  sips -z $sz $sz AppIcon-1024.png --out "$ICONSET/icon_${sz}x${sz}.png" >/dev/null
  sips -z $((sz*2)) $((sz*2)) AppIcon-1024.png --out "$ICONSET/icon_${sz}x${sz}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"
cp -R en.lproj es.lproj "$APP/Contents/Resources/" 2>/dev/null || true
swiftc -O -target arm64-apple-macos11.0 -o /tmp/tbap-arm64 Sources/main.swift Sources/Mascot.swift
swiftc -O -target x86_64-apple-macos11.0 -o /tmp/tbap-x86_64 Sources/main.swift Sources/Mascot.swift
lipo -create /tmp/tbap-arm64 /tmp/tbap-x86_64 -output "$APP/Contents/MacOS/TouchBarAIPets"
rm -f /tmp/tbap-arm64 /tmp/tbap-x86_64
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
echo "BUILD_OK $(date +%s)" > build-status.txt
echo "Listo: $APP"

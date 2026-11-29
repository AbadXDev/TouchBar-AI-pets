#!/bin/bash
# Construye el instalador TouchBar-AI-Pets-<version>.pkg (app en /Applications +
# arranque automático). Funciona desde scripts/touchbar-ai-pets/ o desde la raíz del repo.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
if [ -d "$HERE/../../touchbar-ai-pets" ]; then
  PROJ="$(cd "$HERE/../../touchbar-ai-pets" && pwd)"
else
  PROJ="$HERE"
fi
bash "$HERE/build.sh"
VERSION="$(plutil -extract CFBundleShortVersionString raw "$PROJ/Info.plist")"
chmod +x "$PROJ/installer/preinstall" "$PROJ/installer/postinstall"
STAGE="$(mktemp -d)"
mkdir -p "$STAGE/Applications"
cp -R "$PROJ/TouchBar AI Pets.app" "$STAGE/Applications/"
OUT="$PROJ/TouchBar-AI-Pets-$VERSION.pkg"
rm -f "$OUT"
pkgbuild --root "$STAGE" --scripts "$PROJ/installer" --identifier dev.abadx.touchbaraipets.pkg --version "$VERSION" --install-location / "$OUT"
rm -rf "$STAGE"
echo "Instalador listo: $OUT"

#!/bin/bash
# Instala TouchBar AI Pets: compila, deja arranque automático al iniciar sesión y la abre.
# Uso: ./install.sh [--uninstall]
set -e
cd "$(dirname "$0")"
LABEL="dev.abadx.touchbaraipets"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
APP_PATH="$(pwd)/TouchBar AI Pets.app"

if [ "$1" = "--uninstall" ]; then
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
  rm -f "$PLIST"
  pkill -f TouchBarAIPets || true
  echo "TouchBar AI Pets desinstalado (la app compilada sigue en esta carpeta)."
  exit 0
fi

MODEL="$(sysctl -n hw.model 2>/dev/null)"
case "$MODEL" in
  MacBookPro13,2|MacBookPro13,3|MacBookPro14,2|MacBookPro14,3|MacBookPro15,1|MacBookPro15,2|MacBookPro15,4|MacBookPro16,1|MacBookPro16,2|MacBookPro16,3|MacBookPro16,4|MacBookPro17,1|Mac14,7)
    ;;
  *)
    echo "Tu Mac ($MODEL) no está soportada porque no tiene Touch Bar."
    echo "Sin Touch Bar, esta app no tiene gracia. No se instaló nada."
    exit 1
    ;;
esac

./build.sh
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Application Support/TouchBarMuse"
cat > "$PLIST" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>Label</key>
\t<string>$LABEL</string>
\t<key>ProgramArguments</key>
\t<array>
\t\t<string>$APP_PATH/Contents/MacOS/TouchBarAIPets</string>
\t</array>
\t<key>RunAtLoad</key>
\t<true/>
\t<key>ProcessType</key>
\t<string>Interactive</string>
</dict>
</plist>
EOF
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "TouchBar AI Pets instalado y corriendo. Mira tu Touch Bar ✨"

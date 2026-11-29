#!/bin/bash
# Cambia el estado que muestra la mascota de Muse.
# Uso: ./musebar.sh idle|working|waiting|done "texto de la tarea"
STATE="${1:-idle}"
TASK="${2:-}"
DIR="$HOME/Library/Application Support/TouchBarMuse"
mkdir -p "$DIR"
printf '{"state":"%s","task":"%s","since":%s}' "$STATE" "$TASK" "$(date +%s)" > "$DIR/state.json"
echo "Estado: $STATE — $TASK"

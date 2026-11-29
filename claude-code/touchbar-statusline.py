#!/usr/bin/env python3
# Statusline de Claude Code para TouchBar AI Pets.
# Claude Code le pasa un JSON por stdin; guardamos una copia normalizada en
# ~/.claude/claudebar/status.json (la lee la app) y mostramos una línea corta.
import sys, json, os

def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        print("Claude")
        return
    out_dir = os.path.expanduser("~/.claude/claudebar")
    os.makedirs(out_dir, exist_ok=True)
    tmp = os.path.join(out_dir, "status.json.tmp")
    final = os.path.join(out_dir, "status.json")
    with open(tmp, "w") as f:
        json.dump(data, f)
    os.replace(tmp, final)
    model = (data.get("model") or {}).get("display_name", "Claude")
    ctx = data.get("context_window") or {}
    pct = ctx.get("used_percentage")
    line = model
    if pct is not None:
        line += f" · ctx {round(pct)}%"
    print(line)

if __name__ == "__main__":
    main()

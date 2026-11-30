#!/usr/bin/env python3
# Fusiona la integración de TouchBar AI Pets en ~/.claude/settings.json
# (hace respaldo antes). Uso: install-claude-code-integration.py [--uninstall]
import json, os, shutil, sys

HERE = os.path.dirname(os.path.abspath(__file__))
SETTINGS = os.path.expanduser("~/.claude/settings.json")
STATUSLINE = os.path.join(HERE, "touchbar-statusline.py")
HOOK = os.path.join(HERE, "touchbar-hook.py")
EVENTS = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Notification", "Stop", "SessionEnd"]

def load():
    if os.path.exists(SETTINGS):
        with open(SETTINGS) as f:
            return json.load(f)
    return {}

def save(cfg):
    os.makedirs(os.path.dirname(SETTINGS), exist_ok=True)
    if os.path.exists(SETTINGS):
        shutil.copy(SETTINGS, SETTINGS + ".bak-touchbar")
    with open(SETTINGS, "w") as f:
        json.dump(cfg, f, indent=2)

def is_ours(cmd):
    return isinstance(cmd, str) and ("touchbar-statusline.py" in cmd or "touchbar-hook.py" in cmd)

def main():
    cfg = load()
    if "--uninstall" in sys.argv:
        if is_ours((cfg.get("statusLine") or {}).get("command", "")):
            cfg.pop("statusLine", None)
        hooks = cfg.get("hooks", {})
        for ev in list(hooks):
            hooks[ev] = [h for h in hooks[ev] if not any(is_ours(x.get("command", "")) for x in h.get("hooks", []))]
            if not hooks[ev]:
                hooks.pop(ev)
        if not hooks:
            cfg.pop("hooks", None)
        save(cfg)
        print("Integración retirada de ~/.claude/settings.json (respaldo en settings.json.bak-touchbar)")
        return
    cfg["statusLine"] = {"type": "command", "command": f'python3 "{STATUSLINE}"'}
    hooks = cfg.setdefault("hooks", {})
    for ev in EVENTS:
        entries = hooks.setdefault(ev, [])
        if not any(is_ours(x.get("command", "")) for h in entries for x in h.get("hooks", [])):
            entries.append({"hooks": [{"type": "command", "command": f'python3 "{HOOK}"'}]})
    save(cfg)
    print("Integración instalada en ~/.claude/settings.json (respaldo en settings.json.bak-touchbar)")

if __name__ == "__main__":
    main()

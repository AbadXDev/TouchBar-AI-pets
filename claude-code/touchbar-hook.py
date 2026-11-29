#!/usr/bin/env python3
# Hook de Claude Code para TouchBar AI Pets.
# Escribe ~/.claude/claudebar/sessions/<session_id> con el formato:
#   estado desde inicioTrabajo actualizado herramienta
# estados: working | waiting | done | idle
import sys, json, os, time

def main():
    try:
        data = json.load(sys.stdin)
    except Exception:
        return
    event = data.get("hook_event_name", "")
    sid = data.get("session_id", "unknown")
    tool = data.get("tool_name", "") or ""
    out_dir = os.path.expanduser("~/.claude/claudebar/sessions")
    os.makedirs(out_dir, exist_ok=True)
    path = os.path.join(out_dir, sid)
    now = int(time.time())

    if event == "SessionEnd":
        try: os.remove(path)
        except OSError: pass
        return

    # Leer el estado anterior para conservar "desde" e "inicioTrabajo".
    prev_state, prev_since, prev_work = "idle", now, now
    try:
        parts = open(path).read().split()
        if len(parts) >= 3:
            prev_state, prev_since, prev_work = parts[0], int(parts[1]), int(parts[2])
    except Exception:
        pass

    state, since, work = prev_state, prev_since, prev_work
    if event == "UserPromptSubmit":
        state, since, work = "working", now, now
    elif event in ("PreToolUse", "PostToolUse"):
        if state != "working":
            since = now
        state = "working"
    elif event == "Notification":
        state, since = "waiting", now
    elif event == "Stop":
        state, since = "done", now
    elif event == "SessionStart":
        state, since, work = "idle", now, now
    else:
        return

    tmp = path + ".tmp"
    with open(tmp, "w") as f:
        f.write(f"{state} {since} {work} {now} {tool}")
    os.replace(tmp, path)

if __name__ == "__main__":
    main()

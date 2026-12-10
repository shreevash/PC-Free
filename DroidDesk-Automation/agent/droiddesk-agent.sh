#!/data/data/com.termux/files/usr/bin/bash
# Safe local poller: GitHub supplies only an allow-listed action name, never shell code.
set -u
ROOT="$HOME"
STATE="$HOME/.droiddesk-last-task"
LOG="$HOME/droiddesk-agent.log"
TASK_URL="https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/control/task.json"
TMP="$HOME/.droiddesk-task.json"

log() { printf '[%s] %s\n' "$(date -Iseconds)" "$*" | tee -a "$LOG"; }

for bin in curl python; do
  command -v "$bin" >/dev/null 2>&1 || { log "Missing dependency: $bin"; exit 1; }
done

curl -fsSL --connect-timeout 10 --max-time 20 "$TASK_URL" -o "$TMP" || {
  log "Could not fetch task manifest; no action taken."
  exit 1
}

readarray -t parsed < <(python - "$TMP" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    d = json.load(f)
task_id = d.get("task_id")
action = d.get("action")
if not isinstance(task_id, str) or not task_id or len(task_id) > 100:
    raise SystemExit("invalid task_id")
if action not in {"none", "status", "start_desktop", "stop_desktop"}:
    raise SystemExit("unsupported action")
print(task_id)
print(action)
PY
) || { log "Invalid manifest; no action taken."; exit 1; }

task_id="${parsed[0]:-}"
action="${parsed[1]:-}"
[ -n "$task_id" ] && [ -n "$action" ] || { log "Empty task data; no action taken."; exit 1; }
last="$(cat "$STATE" 2>/dev/null || true)"
[ "$task_id" != "$last" ] || { log "No new task."; exit 0; }

case "$action" in
  none) log "No-op task received." ;;
  status)
    log "Checking local services."
    pgrep -f 'termux-x11.*:0' >/dev/null && log "X11=RUNNING" || log "X11=STOPPED"
    pgrep -x xfce4-session >/dev/null && log "XFCE=RUNNING" || log "XFCE=STOPPED"
    proot-distro login ubuntu -- /usr/bin/true >/dev/null 2>&1 && log "UBUNTU=OK" || log "UBUNTU=FAILED"
    ;;
  start_desktop)
    [ -x "$ROOT/start-x11.sh" ] || { log "Missing ~/start-x11.sh"; exit 1; }
    log "Starting/recovering local desktop."
    bash "$ROOT/start-x11.sh" >>"$LOG" 2>&1
    ;;
  stop_desktop)
    [ -x "$ROOT/stop-linux.sh" ] || { log "Missing ~/stop-linux.sh"; exit 1; }
    log "Stopping local desktop."
    bash "$ROOT/stop-linux.sh" >>"$LOG" 2>&1
    ;;
esac

printf '%s' "$task_id" > "$STATE"
log "Task processed: $task_id ($action)"

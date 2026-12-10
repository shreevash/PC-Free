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

curl -fsSL --connect-timeout 10 --max-time 20 "${TASK_URL}?_=$(date +%s)" -o "$TMP" || {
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
if action not in {"none", "status", "start_desktop", "stop_desktop", "launch_code_oss"}:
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
    pgrep -f 'xfce4-session|xfce4-panel|xfwm4' >/dev/null && log "XFCE=RUNNING" || log "XFCE=STOPPED"
    proot-distro login ubuntu -- /usr/bin/true >/dev/null 2>&1 && log "UBUNTU=OK" || log "UBUNTU=FAILED"
    ;;
  start_desktop)
    [ -f "$ROOT/start-x11.sh" ] || { log "Missing ~/start-x11.sh"; exit 1; }
    log "Launching desktop recovery in background."
    nohup bash "$ROOT/start-x11.sh" >>"$LOG" 2>&1 </dev/null &
    launch_pid=$!
    log "Desktop launcher PID=$launch_pid"
    ready=0
    for attempt in $(seq 1 45); do
      if pgrep -f 'xfce4-session|xfce4-panel|xfwm4' >/dev/null 2>&1; then
        ready=1
        break
      fi
      sleep 1
    done
    if [ "$ready" -eq 1 ]; then
      log "XFCE=RUNNING (desktop launch confirmed)."
    else
      log "XFCE not detected after 45 seconds; inspect $LOG."
      exit 1
    fi
    ;;
  launch_code_oss)
    pgrep -f "[/]code-oss" >/dev/null 2>&1 && { log "Code OSS already appears to be running."; }
    if ! pgrep -f "[/]code-oss" >/dev/null 2>&1; then
      CODE_BIN="$(command -v code-oss || true)"
      [ -n "$CODE_BIN" ] || { log "Code OSS command not found in Termux PATH."; exit 1; }
      log "Launching Code OSS from Termux: $CODE_BIN"
      nohup "$CODE_BIN" >/dev/null 2>>"$LOG" </dev/null &
      sleep 3
      pgrep -f "[/]code-oss" >/dev/null 2>&1 || { log "Code OSS launch was not confirmed; inspect X11/Code OSS logs."; exit 1; }
      log "CODE_OSS=RUNNING"
    fi
    ;;
  stop_desktop)
    [ -f "$ROOT/stop-linux.sh" ] || { log "Missing ~/stop-linux.sh"; exit 1; }
    log "Stopping local desktop."
    bash "$ROOT/stop-linux.sh" >>"$LOG" 2>&1
    ;;
esac

printf '%s' "$task_id" > "$STATE"
log "Task processed: $task_id ($action)"

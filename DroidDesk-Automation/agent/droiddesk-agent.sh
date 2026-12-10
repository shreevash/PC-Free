#!/data/data/com.termux/files/usr/bin/bash
# DroidDesk local agent: fixed allow-list only; never executes shell text from GitHub.
set -u
HOME_DIR="$HOME"
STATE="$HOME_DIR/.droiddesk-last-task"
LOG="$HOME_DIR/droiddesk-agent.log"
TASK_URL="https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/control/task.json"
TMP="$HOME_DIR/.droiddesk-task.json"

log() { printf '[%s] %s\n' "$(date -Iseconds)" "$*" >> "$LOG"; }

for bin in curl python; do
  if ! command -v "$bin" >/dev/null 2>&1; then
    log "ERROR missing dependency: $bin"
    exit 1
  fi
done

if ! curl -fsSL --retry 2 --connect-timeout 10 --max-time 25 "${TASK_URL}?nocache=$(date +%s)" -o "$TMP"; then
  log "ERROR cannot download task manifest"
  exit 1
fi

TASK_DATA="$(python - "$TMP" <<'PY'
import json, sys
with open(sys.argv[1], encoding="utf-8") as f:
    d = json.load(f)
task_id = d.get("task_id")
action = d.get("action")
allowed = {"none", "status", "start_desktop", "stop_desktop", "launch_code_oss", "setup_accessdroid", "setup_voice_control", "setup_box64"}
if not isinstance(task_id, str) or not task_id or len(task_id) > 100:
    raise SystemExit("invalid task_id")
if action not in allowed:
    raise SystemExit("unsupported action")
print(task_id)
print(action)
PY
)" || { log "ERROR invalid task manifest"; exit 1; }

task_id="$(printf '%s\n' "$TASK_DATA" | sed -n '1p')"
action="$(printf '%s\n' "$TASK_DATA" | sed -n '2p')"
if [ -z "$task_id" ] || [ -z "$action" ]; then
  log "ERROR empty task data"
  exit 1
fi
last="$(cat "$STATE" 2>/dev/null || true)"
if [ "$task_id" = "$last" ]; then
  log "No new task ($task_id)"
  exit 0
fi

case "$action" in
  none)
    log "No-op task received."
    ;;
  status)
    pgrep -f 'xfce4-session|xfce4-panel|xfwm4' >/dev/null 2>&1 && log "XFCE=RUNNING" || log "XFCE=STOPPED"
    ;;
  start_desktop)
    if [ ! -f "$HOME_DIR/start-x11.sh" ]; then log "ERROR missing ~/start-x11.sh"; exit 1; fi
    log "Starting desktop launcher in background."
    nohup bash "$HOME_DIR/start-x11.sh" >> "$LOG" 2>&1 </dev/null &
    log "Desktop launcher started (PID $!)."
    ;;
  launch_code_oss)
    CODE_BIN="$(command -v code-oss 2>/dev/null || true)"
    if [ -z "$CODE_BIN" ] && [ -x /data/data/com.termux/files/usr/bin/code-oss ]; then
      CODE_BIN="/data/data/com.termux/files/usr/bin/code-oss"
    fi
    if [ -z "$CODE_BIN" ]; then
      log "ERROR Code OSS executable not found in Termux."
      exit 1
    fi
    export DISPLAY="${DISPLAY:-:0}"
    export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-$TMPDIR}"
    log "Launching Code OSS with DISPLAY=$DISPLAY"
    nohup "$CODE_BIN" --no-sandbox --disable-gpu --disable-dev-shm-usage >> "$LOG" 2>&1 </dev/null &
    launch_pid=$!
    sleep 3
    if kill -0 "$launch_pid" 2>/dev/null; then
      log "Code OSS launcher is still running (PID $launch_pid)."
    else
      log "Code OSS launcher exited; recent output follows:"
      tail -n 25 "$LOG" > "$HOME_DIR/droiddesk-code-oss-launch-tail.log"
    fi
    ;;
  setup_accessdroid)
    SETUP="$HOME_DIR/.droiddesk-automation/setup-accessdroid.sh"
    mkdir -p "$(dirname "$SETUP")"
    if ! curl -fsSL --retry 2 --connect-timeout 10 --max-time 60 "https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent/setup-accessdroid.sh?nocache=$(date +%s)" -o "$SETUP"; then
      log "ERROR could not download AccessDroid setup script."
      exit 1
    fi
    chmod 700 "$SETUP"
    log "Preparing AccessDroid accessibility bridge."
    bash "$SETUP" >> "$LOG" 2>&1 || { log "AccessDroid setup did not complete; see setup output above."; exit 1; }
    ;;
  setup_box64)
    SETUP="$HOME_DIR/.droiddesk-automation/setup-box64.sh"
    mkdir -p "$(dirname "$SETUP")"
    if ! curl -fsSL --retry 3 --connect-timeout 10 --max-time 60 "https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent/setup-box64.sh?nocache=$(date +%s)" -o "$SETUP"; then
      log "ERROR could not download Box64 setup script."
      exit 1
    fi
    chmod 700 "$SETUP"
    log "Starting Box64 ARM64 compatibility setup inside Ubuntu."
    bash "$SETUP" >> "$LOG" 2>&1 || { log "Box64 setup failed; see setup output above."; exit 1; }
    ;;
  setup_voice_control)
    SETUP="$HOME_DIR/.droiddesk-automation/setup-voice-control.sh"
    mkdir -p "$(dirname "$SETUP")"
    if ! curl -fsSL --retry 3 --connect-timeout 10 --max-time 60 "https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent/setup-voice-control.sh?nocache=$(date +%s)" -o "$SETUP"; then
      log "ERROR could not download voice-control setup script."
      exit 1
    fi
    chmod 700 "$SETUP"
    log "Installing voice commands and local emergency recovery."
    bash "$SETUP" >> "$LOG" 2>&1 || { log "Voice-control setup failed; see setup output above."; exit 1; }
    ;;
  stop_desktop)
    if [ ! -f "$HOME_DIR/stop-linux.sh" ]; then log "ERROR missing ~/stop-linux.sh"; exit 1; fi
    bash "$HOME_DIR/stop-linux.sh" >> "$LOG" 2>&1
    log "Desktop stop requested."
    ;;
esac

printf '%s' "$task_id" > "$STATE"
log "Task processed: $task_id ($action)"

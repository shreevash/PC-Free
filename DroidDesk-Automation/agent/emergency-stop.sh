#!/data/data/com.termux/files/usr/bin/bash
# Emergency recovery deliberately does not depend on Accessibility or GitHub.
set +e
HOME_DIR="$HOME"
LOG="$HOME_DIR/droiddesk-emergency-stop.log"
log(){ printf '[%s] %s\n' "$(date -Iseconds)" "$*" >> "$LOG"; }
log "Emergency stop requested."
# Stop the GitHub polling loop using its PID file.
PIDFILE="$HOME_DIR/.droiddesk-agent.pid"
if [ -s "$PIDFILE" ]; then
  pid="$(cat "$PIDFILE" 2>/dev/null)"
  case "$pid" in *[!0-9]*|"") ;; *) kill "$pid" 2>/dev/null || true ;; esac
  rm -f "$PIDFILE"
fi
# Stop the voice listener if it is still alive.
VPIDFILE="$HOME_DIR/.droiddesk-voice.pid"
if [ -s "$VPIDFILE" ]; then
  vpid="$(cat "$VPIDFILE" 2>/dev/null)"
  case "$vpid" in *[!0-9]*|"") ;; *) kill "$vpid" 2>/dev/null || true ;; esac
  rm -f "$VPIDFILE"
fi
# Stop the Linux desktop through the existing local shutdown script.
if [ -x "$HOME_DIR/stop-linux.sh" ] || [ -f "$HOME_DIR/stop-linux.sh" ]; then
  bash "$HOME_DIR/stop-linux.sh" >>"$LOG" 2>&1 || true
fi
# Leave the user at Android Home. Do not attempt privileged force-stop or alter
# Accessibility settings; Android reserves those actions for the user/system.
am start -a android.intent.action.MAIN -c android.intent.category.HOME >>"$LOG" 2>&1 || true
log "Recovery actions sent: agent/voice stop, Linux desktop stop, Android Home."

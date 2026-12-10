#!/data/data/com.termux/files/usr/bin/bash
# Repeated Android speech-recognition prompts; only two fixed phrases are accepted.
set -u
HOME_DIR="$HOME"
BIN="$HOME_DIR/bin"
LOG="$HOME_DIR/droiddesk-voice.log"
PIDFILE="$HOME_DIR/.droiddesk-voice.pid"
mkdir -p "$BIN"
log(){ printf '[%s] %s\n' "$(date -Iseconds)" "$*" >> "$LOG"; }

if ! command -v termux-speech-to-text >/dev/null 2>&1; then
  log "ERROR termux-speech-to-text unavailable. Install Termux:API app and run: pkg install termux-api"
  exit 1
fi

log "Voice command listener started. Say: ChatGPT start / ChatGPT stop"
while true; do
  spoken="$(termux-speech-to-text 2>>"$LOG" || true)"
  normalized="$(printf '%s' "$spoken" | tr '[:upper:]' '[:lower:]' | tr -s '[:space:]' ' ' | sed 's/^ //;s/ $//')"
  case "$normalized" in
    "chatgpt start"|"chat gpt start")
      log "Recognized START."
      bash "$HOME_DIR/start-droiddesk-automation.sh" >>"$LOG" 2>&1 || true
      (am start -a android.intent.action.MAIN -c android.intent.category.LAUNCHER -p com.openai.chatgpt >>"$LOG" 2>&1 || monkey -p com.openai.chatgpt 1 >>"$LOG" 2>&1 || true)
      ;;
    "chatgpt stop"|"chat gpt stop")
      log "Recognized STOP. Running local emergency recovery."
      bash "$BIN/droiddesk-emergency-stop.sh" >>"$LOG" 2>&1 || true
      log "Automation stopped; voice controller remains available for the next START phrase."
      ;;
    "")
      sleep 1
      ;;
    *)
      log "Ignored unrecognized phrase."
      ;;
  esac
done

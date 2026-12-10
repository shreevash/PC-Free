#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail
BIN="$HOME/bin"
mkdir -p "$BIN"
BASE="https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent"
curl -fsSL --retry 3 "$BASE/voice-control.sh" -o "$BIN/droiddesk-voice-control.sh"
curl -fsSL --retry 3 "$BASE/emergency-stop.sh" -o "$BIN/droiddesk-emergency-stop.sh"
chmod 700 "$BIN/droiddesk-voice-control.sh" "$BIN/droiddesk-emergency-stop.sh"

cat > "$HOME/start-droiddesk-voice.sh" <<'START'
#!/data/data/com.termux/files/usr/bin/bash
set -eu
SCRIPT="$HOME/bin/droiddesk-voice-control.sh"
PIDFILE="$HOME/.droiddesk-voice.pid"
if [ -s "$PIDFILE" ] && kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
  echo "DroidDesk voice listener already running."
  exit 0
fi
if ! command -v termux-speech-to-text >/dev/null 2>&1; then
  echo "Termux:API command missing. Run: pkg install termux-api"
  echo "Also install the separate Termux:API Android app and grant microphone permission."
  exit 1
fi
nohup bash "$SCRIPT" >>"$HOME/droiddesk-voice.log" 2>&1 </dev/null &
echo "$!" > "$PIDFILE"
sleep 2
if kill -0 "$(cat "$PIDFILE")" 2>/dev/null; then
  echo "Voice listener started. Say: ChatGPT start / ChatGPT stop"
else
  rm -f "$PIDFILE"
  echo "Voice listener failed. Check ~/droiddesk-voice.log"
  exit 1
fi
START
chmod 700 "$HOME/start-droiddesk-voice.sh"

cat > "$HOME/stop-droiddesk-voice.sh" <<'STOP'
#!/data/data/com.termux/files/usr/bin/bash
PIDFILE="$HOME/.droiddesk-voice.pid"
if [ -s "$PIDFILE" ]; then
  pid="$(cat "$PIDFILE" 2>/dev/null || true)"
  case "$pid" in *[!0-9]*|"") ;; *) kill "$pid" 2>/dev/null || true ;; esac
  rm -f "$PIDFILE"
fi
echo "Voice listener stop signal sent."
STOP
chmod 700 "$HOME/stop-droiddesk-voice.sh"

if ! command -v termux-speech-to-text >/dev/null 2>&1; then
  echo "[DroidDesk] Installing Termux:API command package..."
  pkg install -y termux-api || true
fi
if command -v termux-speech-to-text >/dev/null 2>&1; then
  bash "$HOME/start-droiddesk-voice.sh"
else
  echo "[DroidDesk] Voice scripts installed, but Termux:API Android companion app/command is unavailable."
  echo "[DroidDesk] Install the official Termux:API app, then run: bash ~/start-droiddesk-voice.sh"
fi
echo "[DroidDesk] Emergency recovery is local and does not depend on Accessibility or GitHub."
echo "[DroidDesk] Manual fallback: bash ~/bin/droiddesk-emergency-stop.sh"

#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail

BASE_URL="https://raw.githubusercontent.com/shreevash/PC-Free/droiddesk-automation-bootstrap/DroidDesk-Automation/agent"
DEST="$HOME/.droiddesk-automation"
mkdir -p "$DEST"

for bin in curl python bash; do
  command -v "$bin" >/dev/null 2>&1 || {
    echo "Missing required command: $bin"
    exit 1
  }
done

curl -fsSL "$BASE_URL/droiddesk-agent.sh" -o "$DEST/droiddesk-agent.sh"
bash -n "$DEST/droiddesk-agent.sh"
chmod 700 "$DEST/droiddesk-agent.sh"

cat > "$DEST/agent-loop.sh" <<'LOOP'
#!/data/data/com.termux/files/usr/bin/bash
set -u
AGENT="$HOME/.droiddesk-automation/droiddesk-agent.sh"
LOG="$HOME/droiddesk-agent-loop.log"
while true; do
  bash "$AGENT" >>"$LOG" 2>&1 || true
  sleep 60
done
LOOP
chmod 700 "$DEST/agent-loop.sh"

cat > "$HOME/start-droiddesk-automation.sh" <<'START'
#!/data/data/com.termux/files/usr/bin/bash
set -e
DIR="$HOME/.droiddesk-automation"
if pgrep -f '[a]gent-loop.sh' >/dev/null 2>&1; then
  echo "DroidDesk automation agent is already running."
  exit 0
fi
nohup bash "$DIR/agent-loop.sh" >/dev/null 2>&1 &
sleep 1
pgrep -af '[a]gent-loop.sh' || {
  echo "Agent failed to start; inspect ~/droiddesk-agent-loop.log"
  exit 1
}
echo "DroidDesk automation agent started. Poll interval: 60 seconds."
START
chmod 700 "$HOME/start-droiddesk-automation.sh"

cat > "$HOME/stop-droiddesk-automation.sh" <<'STOP'
#!/data/data/com.termux/files/usr/bin/bash
pkill -f '[a]gent-loop.sh' 2>/dev/null || true
echo "DroidDesk automation agent stopped."
STOP
chmod 700 "$HOME/stop-droiddesk-automation.sh"

echo "INSTALL OK"
echo "Start: bash ~/start-droiddesk-automation.sh"
echo "Stop:  bash ~/stop-droiddesk-automation.sh"
echo "Logs:  tail -n 60 ~/droiddesk-agent-loop.log"

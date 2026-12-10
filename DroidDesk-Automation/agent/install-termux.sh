#!/data/data/com.termux/files/usr/bin/bash
set -Eeuo pipefail

BASE_URL="https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent"
DEST="$HOME/.droiddesk-automation"
LOG="$HOME/droiddesk-agent-install.log"

say() { printf '[DroidDesk] %s\n' "$*" | tee -a "$LOG"; }
fail() { say "ERROR: $*"; exit 1; }
trap 'fail "Installer stopped at line $LINENO (exit $?). Check $LOG"' ERR

say "Installer started."
for bin in curl python bash nohup; do
  command -v "$bin" >/dev/null 2>&1 || fail "Missing command: $bin"
done
mkdir -p "$DEST"

say "Downloading the local agent from GitHub..."
curl --fail --location --silent --show-error --retry 3 --connect-timeout 15 --max-time 60 \
  "$BASE_URL/droiddesk-agent.sh" -o "$DEST/droiddesk-agent.sh"
[ -s "$DEST/droiddesk-agent.sh" ] || fail "Agent download was empty."
bash -n "$DEST/droiddesk-agent.sh" || fail "Agent syntax check failed."
chmod 700 "$DEST/droiddesk-agent.sh"

cat > "$DEST/agent-loop.sh" <<'LOOP'
#!/data/data/com.termux/files/usr/bin/bash
set -u
DIR="$HOME/.droiddesk-automation"
LOG="$HOME/droiddesk-agent-loop.log"
while true; do
  bash "$DIR/droiddesk-agent.sh" >>"$LOG" 2>&1 || true
  sleep 60
done
LOOP
chmod 700 "$DEST/agent-loop.sh"

cat > "$HOME/start-droiddesk-automation.sh" <<'START'
#!/data/data/com.termux/files/usr/bin/bash
set -eu
DIR="$HOME/.droiddesk-automation"
PIDFILE="$HOME/.droiddesk-agent.pid"
if [ -s "$PIDFILE" ]; then
  oldpid="$(cat "$PIDFILE" 2>/dev/null || true)"
  if [ -n "$oldpid" ] && kill -0 "$oldpid" 2>/dev/null; then
    echo "DroidDesk agent already running (PID $oldpid)."
    exit 0
  fi
fi
nohup bash "$DIR/agent-loop.sh" >/dev/null 2>&1 &
pid=$!
echo "$pid" > "$PIDFILE"
sleep 2
if kill -0 "$pid" 2>/dev/null; then
  echo "DroidDesk agent RUNNING (PID $pid); checks GitHub every 60 seconds."
  echo "Log: ~/droiddesk-agent-loop.log"
else
  rm -f "$PIDFILE"
  echo "Agent failed to stay running. Recent log:"
  tail -n 40 "$HOME/droiddesk-agent-loop.log" 2>/dev/null || true
  exit 1
fi
START
chmod 700 "$HOME/start-droiddesk-automation.sh"

cat > "$HOME/stop-droiddesk-automation.sh" <<'STOP'
#!/data/data/com.termux/files/usr/bin/bash
PIDFILE="$HOME/.droiddesk-agent.pid"
if [ -s "$PIDFILE" ]; then
  pid="$(cat "$PIDFILE" 2>/dev/null || true)"
  if [ -n "$pid" ]; then kill "$pid" 2>/dev/null || true; fi
  rm -f "$PIDFILE"
fi
echo "DroidDesk agent stop signal sent."
STOP
chmod 700 "$HOME/stop-droiddesk-automation.sh"

say "Running the agent once to verify GitHub connectivity..."
bash "$DEST/droiddesk-agent.sh" || fail "Agent's first run failed; inspect ~/droiddesk-agent.log"
say "Starting the background poller..."
bash "$HOME/start-droiddesk-automation.sh"
say "INSTALL OK"
say "Start: bash ~/start-droiddesk-automation.sh"
say "Stop: bash ~/stop-droiddesk-automation.sh"
say "Logs: tail -n 60 ~/droiddesk-agent-loop.log"

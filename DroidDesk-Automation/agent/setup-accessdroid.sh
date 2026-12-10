#!/data/data/com.termux/files/usr/bin/bash
# One-time compatibility bootstrap: upgrade the existing polling agent and
# install the local voice/emergency-recovery scripts. Does NOT enable or install
# Accessibility; emergency recovery is intentionally independent of it.
set -Eeuo pipefail
BASE="https://raw.githubusercontent.com/shreevash/PC-Free/main/DroidDesk-Automation/agent"
DEST="$HOME/.droiddesk-automation"
mkdir -p "$DEST"
echo "[DroidDesk] Updating local allow-listed agent..."
curl -fsSL --retry 3 "$BASE/droiddesk-agent.sh" -o "$DEST/droiddesk-agent.sh.new"
bash -n "$DEST/droiddesk-agent.sh.new"
chmod 700 "$DEST/droiddesk-agent.sh.new"
mv "$DEST/droiddesk-agent.sh.new" "$DEST/droiddesk-agent.sh"
echo "[DroidDesk] Installing voice start/stop and emergency recovery..."
curl -fsSL --retry 3 "$BASE/setup-voice-control.sh" -o "$DEST/setup-voice-control.sh"
chmod 700 "$DEST/setup-voice-control.sh"
bash "$DEST/setup-voice-control.sh"
echo "[DroidDesk] Starting Box64 build for Ubuntu ARM64..."
curl -fsSL --retry 3 "$BASE/setup-box64.sh" -o "$DEST/setup-box64.sh"
chmod 700 "$DEST/setup-box64.sh"
bash "$DEST/setup-box64.sh"
echo "[DroidDesk] Compatibility update complete. No Accessibility setting was changed."

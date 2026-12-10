#!/data/data/com.termux/files/usr/bin/bash
# Prepare a device-local, per-install-secret AccessDroid bridge.
set -euo pipefail
ROOT="$HOME/bin/accessdroid"
BIN="$HOME/bin"
CONF="$HOME/.config/droiddesk"
SECRET_FILE="$CONF/accessdroid.secret"
mkdir -p "$BIN" "$CONF"

for x in git python openssl; do
  command -v "$x" >/dev/null 2>&1 || { echo "[DroidDesk] Missing dependency: $x"; exit 1; }
done

if [ ! -d "$ROOT/.git" ]; then
  git clone --depth 1 https://github.com/yashas-13/accessdroid-termux.git "$ROOT"
else
  git -C "$ROOT" pull --ff-only
fi

# Never use the upstream public demo secret: generate a private device-local key.
if [ ! -s "$SECRET_FILE" ]; then
  openssl rand -hex 32 > "$SECRET_FILE"
  chmod 600 "$SECRET_FILE"
fi
SECRET="$(cat "$SECRET_FILE")"
export SECRET ROOT BIN

python - <<'PY'
import os, pathlib, re
root=pathlib.Path(os.environ["ROOT"])
secret=os.environ["SECRET"]
java=root/"accessdroid/AccessibilityServiceImpl.java"
cli=root/"amctl"
j=java.read_text()
j2,n=re.subn(r'static final String SECRET = "[^"]*";',
             'static final String SECRET = "'+secret+'";',j,count=1)
if n != 1: raise SystemExit("Could not safely patch Android service secret")
java.write_text(j2)
s=cli.read_text()
s2,n=re.subn(r'^SECRET="[^"]*"$','SECRET="'+secret+'"',s,count=1,flags=re.M)
if n != 1: raise SystemExit("Could not safely patch CLI secret")
# The upstream gesture helper omitted the secret; add it to every action.
s2=s2.replace('local args=(-a "$action")','local args=(-a "$action" --es secret "$SECRET")',1)
cli.write_text(s2)
PY

# Require a local Android SDK toolchain so the APK is built with this device's
# private secret instead of installing the upstream demo APK.
if ! compgen -G "$HOME/android-sdk/platforms/android-*/android.jar" >/dev/null ||
   ! command -v aapt2 >/dev/null 2>&1 ||
   ! command -v javac >/dev/null 2>&1 ||
   ! command -v java >/dev/null 2>&1 ||
   ! command -v zip >/dev/null 2>&1; then
  echo "[DroidDesk] Android SDK build tools are missing."
  echo "[DroidDesk] I did NOT install the upstream APK because it contains a public shared secret."
  echo "[DroidDesk] Required: ~/android-sdk/platforms/android-*/android.jar, aapt2, javac, java, zip."
  exit 2
fi

cd "$ROOT"
bash ./accessdroid/build.sh
install -m 700 "$ROOT/amctl" "$BIN/amctl"

PROPS="$HOME/.termux/termux.properties"
mkdir -p "$(dirname "$PROPS")"
if grep -q '^run-termux-am-socket-server=' "$PROPS" 2>/dev/null; then
  sed -i 's/^run-termux-am-socket-server=.*/run-termux-am-socket-server=true/' "$PROPS"
else
  printf '\nrun-termux-am-socket-server=true\n' >> "$PROPS"
fi
termux-reload-settings 2>/dev/null || true

echo "[DroidDesk] Opening AccessDroid APK installer."
termux-open "$ROOT/build/AccessDroid.apk"
sleep 2
am start -a android.settings.ACCESSIBILITY_SETTINGS >/dev/null 2>&1 || true
echo "[DroidDesk] APK installer and Accessibility settings opened."
echo "[DroidDesk] Install AccessDroid, then enable its Accessibility service."
echo "[DroidDesk] Device-local secret stored privately; it is not sent to GitHub."

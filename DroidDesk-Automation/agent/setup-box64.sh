#!/data/data/com.termux/files/usr/bin/bash
# Build Box64 inside the existing Ubuntu Proot. No Unity files are installed yet.
set -Eeuo pipefail
LOG="$HOME/droiddesk-box64-setup.log"
echo "[Box64] Starting ARM64 compatibility setup in Ubuntu Proot (CA-FIX-R2)." | tee -a "$LOG"
if ! command -v proot-distro >/dev/null 2>&1; then
  echo "[Box64] ERROR: proot-distro is not installed in Termux." | tee -a "$LOG"
  exit 1
fi
if ! proot-distro list | grep -qiE 'installed.*ubuntu|ubuntu.*installed'; then
  echo "[Box64] Checking Ubuntu login availability..."
fi
proot-distro login ubuntu -- bash -lc '
set -Eeuo pipefail
echo "[Box64] Ubuntu architecture: $(dpkg --print-architecture)"
if [ "$(dpkg --print-architecture)" != "arm64" ]; then
  echo "[Box64] ERROR: expected Ubuntu arm64 environment."
  exit 1
fi
avail_kb=$(awk "/MemAvailable:/ {print \$2}" /proc/meminfo)
free_kb=$(df -Pk / | awk "NR==2 {print \$4}")
echo "[Box64] Available RAM: $((avail_kb/1024)) MiB"
echo "[Box64] Free root storage: $((free_kb/1024)) MiB"
if [ "$free_kb" -lt 3145728 ]; then
  echo "[Box64] STOP: need at least 3 GiB free storage before building."
  exit 1
fi
if [ "$avail_kb" -lt 1572864 ]; then
  echo "[Box64] STOP: need at least 1.5 GiB available RAM before building."
  exit 1
fi
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --reinstall ca-certificates
update-ca-certificates --fresh
apt-get install -y --no-install-recommends git cmake build-essential python3
echo "[Box64] CA bundle: $(ls -l /etc/ssl/certs/ca-certificates.crt)"
test -s /etc/ssl/certs/ca-certificates.crt
unset GIT_SSL_CAINFO SSL_CERT_FILE CURL_CA_BUNDLE
git config --global --unset-all http.sslCAInfo 2>/dev/null || true
git config --system --unset-all http.sslCAInfo 2>/dev/null || true
mkdir -p /opt
if [ ! -d /opt/box64-src/.git ]; then
  rm -rf /opt/box64-src
  env -u GIT_SSL_CAINFO -u SSL_CERT_FILE -u CURL_CA_BUNDLE git -c http.sslVerify=true -c http.sslCAInfo=/etc/ssl/certs/ca-certificates.crt clone --depth 1 https://github.com/ptitSeb/box64.git /opt/box64-src
else
  env -u GIT_SSL_CAINFO -u SSL_CERT_FILE -u CURL_CA_BUNDLE git -c http.sslVerify=true -c http.sslCAInfo=/etc/ssl/certs/ca-certificates.crt -C /opt/box64-src pull --ff-only
fi
rm -rf /opt/box64-src/build
cmake -S /opt/box64-src -B /opt/box64-src/build \
  -D ARM64=1 \
  -D CMAKE_C_COMPILER=gcc \
  -D BAD_SIGNAL=ON \
  -D ARM_DYNAREC=ON \
  -D CMAKE_BUILD_TYPE=RelWithDebInfo
cmake --build /opt/box64-src/build --parallel 2
cmake --install /opt/box64-src/build
if command -v ldconfig >/dev/null 2>&1; then ldconfig || true; fi
echo "[Box64] Installed binary: $(command -v box64 || true)"
box64 --version || box64 -v || true
echo "[Box64] BUILD_STAGE_COMPLETE"
' 2>&1 | tee -a "$LOG"
echo "[Box64] Setup command finished. Full log: $LOG" | tee -a "$LOG"

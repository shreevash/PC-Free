#!/data/data/com.termux/files/usr/bin/bash
# DroidDesk: build Box64 on ARM64, then fetch and unpack Unity 6.3 LTS Linux Editor.
# Downloads are fetched by Termux curl (whose CA store is working), then read inside Ubuntu Proot.
set -Eeuo pipefail
LOG="$HOME/droiddesk-box64-setup.log"
CACHE="$HOME/.cache/droiddesk-unity"
mkdir -p "$CACHE"
exec > >(tee -a "$LOG") 2>&1

echo "[DroidDesk] UNITY-ALL-IN-ONE-R3 starting."
command -v proot-distro >/dev/null || { echo "[ERROR] proot-distro missing in Termux."; exit 1; }
command -v curl >/dev/null || { echo "[ERROR] curl missing in Termux."; exit 1; }
command -v tar >/dev/null || { echo "[ERROR] tar missing in Termux."; exit 1; }
command -v xz >/dev/null || { echo "[Unity] Installing Termux xz utility."; pkg install -y xz-utils; }

# Stage 1: Fetch Box64 source outside Ubuntu to avoid the broken Ubuntu-Proot Git TLS path.
BOX64_ARCHIVE="$CACHE/box64-main.tar.gz"
if [ ! -s "$BOX64_ARCHIVE" ] || ! tar -tzf "$BOX64_ARCHIVE" >/dev/null 2>&1; then
  rm -f "$BOX64_ARCHIVE" "$BOX64_ARCHIVE.part"
  echo "[Box64] Downloading source archive through Termux HTTPS..."
  if ! curl -fL --retry 4 --retry-all-errors --connect-timeout 20 --max-time 900 \
      "https://codeload.github.com/ptitSeb/box64/tar.gz/refs/heads/main" -o "$BOX64_ARCHIVE.part"; then
    echo "[Box64] codeload failed; trying GitHub API archive endpoint."
    curl -fL --retry 4 --retry-all-errors --connect-timeout 20 --max-time 900 \
      "https://api.github.com/repos/ptitSeb/box64/tarball/main" -o "$BOX64_ARCHIVE.part"
  fi
  tar -tzf "$BOX64_ARCHIVE.part" >/dev/null
  mv "$BOX64_ARCHIVE.part" "$BOX64_ARCHIVE"
fi
echo "[Box64] Source archive ready: $(du -h "$BOX64_ARCHIVE" | awk '{print $1}')"

# Stage 2: Reuse the existing Box64 installation. Build only if missing.
if proot-distro login ubuntu -- box64 --version >/dev/null 2>&1; then
  echo "[Box64] Existing Box64 installation detected; skipping rebuild."
  proot-distro login ubuntu -- box64 --version
else
  echo "[Box64] Box64 not installed; building once inside Ubuntu."
  proot-distro login ubuntu -- env BOX64_ARCHIVE="$BOX64_ARCHIVE" bash -lc '
set -Eeuo pipefail
echo "[Box64] Ubuntu architecture: $(dpkg --print-architecture)"
[ "$(dpkg --print-architecture)" = arm64 ] || { echo "[ERROR] Ubuntu is not arm64."; exit 1; }
avail_kb=$(awk "/MemAvailable:/ {print \\$2}" /proc/meminfo)
free_kb=$(df -Pk / | awk "NR==2 {print \\$4}")
echo "[Box64] Available RAM: $((avail_kb/1024)) MiB; free disk: $((free_kb/1024)) MiB"
[ "$free_kb" -ge 12582912 ] || { echo "[ERROR] Need 12 GiB free for Box64 plus Unity Editor archive."; exit 1; }
[ "$avail_kb" -ge 1572864 ] || { echo "[ERROR] Available RAM below 1.5 GiB; refusing risky compile."; exit 1; }
[ -r "$BOX64_ARCHIVE" ] || { echo "[ERROR] Cannot read Termux-downloaded source archive from Proot: $BOX64_ARCHIVE"; exit 1; }
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends ca-certificates cmake build-essential python3 pkg-config tar \
  libx11-dev libxext-dev libxrender-dev libxfixes-dev libxcursor-dev libxi-dev \
  libxrandr-dev libxinerama-dev libxkbcommon-dev libwayland-dev libvulkan-dev \
  libgl1-mesa-dev libasound2-dev libpulse-dev libunwind-dev libgtk-3-dev \
  libglib2.0-dev libfontconfig1-dev libfreetype6-dev
mkdir -p /opt/box64-src
rm -rf /opt/box64-src/*
tar -xzf "$BOX64_ARCHIVE" --strip-components=1 -C /opt/box64-src
cmake -S /opt/box64-src -B /opt/box64-src/build \
  -D ARM64=1 -D CMAKE_BUILD_TYPE=Release -D ARM_DYNAREC=ON -D BAD_SIGNAL=ON
cmake --build /opt/box64-src/build --parallel 1
cmake --install /opt/box64-src/build
ldconfig || true
command -v box64
box64 --version || box64 -v
echo "[Box64] BUILD_STAGE_COMPLETE"
'
fi

# Stage 3: Download the official Unity 6.3 LTS Linux Editor installer.
# Official Unity release page links this exact Linux installer.
UNITY_VERSION="6000.3.0f1"
UNITY_CHANGESET="d1870ce95baf"
UNITY_ARCHIVE="$CACHE/Unity-${UNITY_VERSION}.tar.xz"
UNITY_URL="https://download.unity3d.com/download_unity/${UNITY_CHANGESET}/LinuxEditorInstaller/Unity-${UNITY_VERSION}.tar.xz"
if [ ! -s "$UNITY_ARCHIVE" ] || ! xz -t "$UNITY_ARCHIVE" >/dev/null 2>&1; then
  echo "[Unity] Downloading/resuming official Unity ${UNITY_VERSION} Linux Editor archive. This is a large download."
  curl -fL --retry 5 --retry-all-errors --continue-at - --connect-timeout 30 --max-time 14400 "$UNITY_URL" -o "$UNITY_ARCHIVE"
  if ! xz -t "$UNITY_ARCHIVE"; then
    echo "[Unity] Partial archive failed validation; retrying a clean download."
    rm -f "$UNITY_ARCHIVE"
    curl -fL --retry 5 --retry-all-errors --connect-timeout 30 --max-time 14400 "$UNITY_URL" -o "$UNITY_ARCHIVE"
    xz -t "$UNITY_ARCHIVE"
  fi
fi
echo "[Unity] Official Editor archive downloaded: $(du -h "$UNITY_ARCHIVE" | awk '{print $1}')"

# Stage 4: Extract Editor and create a Box64 launcher.
proot-distro login ubuntu -- env UNITY_ARCHIVE="$UNITY_ARCHIVE" UNITY_VERSION="$UNITY_VERSION" bash -lc '
set -Eeuo pipefail
[ -r "$UNITY_ARCHIVE" ] || { echo "[ERROR] Ubuntu Proot cannot read Unity archive: $UNITY_ARCHIVE"; exit 1; }
DEST="/opt/unity-${UNITY_VERSION}"
mkdir -p "$DEST"
if [ ! -x "$DEST/Editor/Unity" ] && [ ! -x "$DEST/Unity" ]; then
  echo "[Unity] Extracting Editor to $DEST (may take several minutes)..."
  tar -xJf "$UNITY_ARCHIVE" -C "$DEST"
fi
UNITY_BIN=$(find "$DEST" -type f -name Unity -perm -u+x -print -quit)
[ -n "$UNITY_BIN" ] || { echo "[ERROR] Unity executable not found after extraction."; find "$DEST" -maxdepth 3 -type f | head -40; exit 1; }
cat > /usr/local/bin/unity-editor-box64 <<EOF
#!/bin/bash
set -e
exec box64 "$UNITY_BIN" "\$@"
EOF
chmod 755 /usr/local/bin/unity-editor-box64
echo "[Unity] Editor executable: $UNITY_BIN"
file "$UNITY_BIN" || true
echo "[Unity] INSTALL_STAGE_COMPLETE"
echo "[Unity] Launcher: /usr/local/bin/unity-editor-box64"
'
echo "[DroidDesk] UNITY-ALL-IN-ONE-R3 finished. Review stages above; log: $LOG"

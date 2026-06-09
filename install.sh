#!/usr/bin/env bash
set -euo pipefail

BF_HOME="$HOME/bobfarms"
BF_BIN="$BF_HOME/bin"
BF_CONFIG="$BF_HOME/configs"
BF_LOGS="$BF_HOME/logs"
BF_BACKUPS="$BF_HOME/backups"

mkdir -p "$BF_HOME" "$BF_BIN" "$BF_CONFIG" "$BF_LOGS" "$BF_BACKUPS"

clear || true
cat <<'BANNER'
██████╗  ██████╗ ██████╗ ███████╗ █████╗ ██████╗ ███╗   ███╗███████╗
██╔══██╗██╔═══██╗██╔══██╗██╔════╝██╔══██╗██╔══██╗████╗ ████║██╔════╝
██████╔╝██║   ██║██████╔╝█████╗  ███████║██████╔╝██╔████╔██║███████╗
██╔══██╗██║   ██║██╔══██╗██╔══╝  ██╔══██║██╔══██╗██║╚██╔╝██║╚════██║
██████╔╝╚██████╔╝██████╔╝██║     ██║  ██║██║  ██║██║ ╚═╝ ██║███████║
╚═════╝  ╚═════╝ ╚═════╝ ╚═╝     ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝     ╚═╝╚══════╝
                  USERLAND MINER v1 — PHONE FARM EDITION
BANNER

printf '\n[+] Installing base packages...\n'
sudo apt update || apt update
sudo apt install -y curl wget nano jq git screen tmux htop procps ca-certificates tar gzip || true

cat > "$BF_CONFIG/bf.env" <<'ENV'
# BobFarms UserLAnd config
BF_WORKER="BF001"
BF_WALLET="CHANGE_ME_WALLET"
BF_POOL_URL="CHANGE_ME_POOL:PORT"
BF_THREADS="auto"
BF_ALGO="rx/0"
BF_DONATE_LEVEL="1"
BF_API_URL=""
ENV

cat > "$BF_CONFIG/presets.json" <<'JSON'
{
  "presets": [
    {
      "name": "BobFarms Tari/XTM Proxy",
      "algo": "rx/0",
      "pool": "CHANGE_ME_TARI_PROXY:3333",
      "miner": "xmrig"
    },
    {
      "name": "BobFarms Zephyr RandomX",
      "algo": "rx/0",
      "pool": "CHANGE_ME_ZEPHYR_POOL:PORT",
      "miner": "xmrig"
    },
    {
      "name": "Custom RandomX Pool",
      "algo": "rx/0",
      "pool": "pool.example.com:3333",
      "miner": "xmrig"
    }
  ]
}
JSON

cat > "$BF_BIN/bf-banner" <<'EOF2'
#!/usr/bin/env bash
cat <<'BANNER'
╔══════════════════════════════════════════════════════════════╗
║                  B O B F A R M S   U B U N T U              ║
║             USERLAND MINER / PHONE FARM EDITION             ║
╚══════════════════════════════════════════════════════════════╝
BANNER
EOF2
chmod +x "$BF_BIN/bf-banner"

cat > "$BF_BIN/bf-config" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
BF_CONFIG="$BF_HOME/configs"
ENV_FILE="$BF_CONFIG/bf.env"
[ -f "$ENV_FILE" ] && source "$ENV_FILE"

echo "BobFarms config setup"
read -rp "Worker name [$BF_WORKER]: " worker
read -rp "Wallet [$BF_WALLET]: " wallet
read -rp "Pool URL host:port [$BF_POOL_URL]: " pool
read -rp "Algo [$BF_ALGO]: " algo
read -rp "Threads, use auto or number [$BF_THREADS]: " threads

BF_WORKER="${worker:-$BF_WORKER}"
BF_WALLET="${wallet:-$BF_WALLET}"
BF_POOL_URL="${pool:-$BF_POOL_URL}"
BF_ALGO="${algo:-$BF_ALGO}"
BF_THREADS="${threads:-$BF_THREADS}"

cat > "$ENV_FILE" <<ENV
# BobFarms UserLAnd config
BF_WORKER="$BF_WORKER"
BF_WALLET="$BF_WALLET"
BF_POOL_URL="$BF_POOL_URL"
BF_THREADS="$BF_THREADS"
BF_ALGO="$BF_ALGO"
BF_DONATE_LEVEL="${BF_DONATE_LEVEL:-1}"
BF_API_URL="${BF_API_URL:-}"
ENV

echo "[+] Saved $ENV_FILE"
EOF2
chmod +x "$BF_BIN/bf-config"

cat > "$BF_BIN/bf-make-xmrig-config" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
source "$BF_HOME/configs/bf.env"
OUT="$BF_HOME/configs/xmrig-config.json"

if [ "$BF_THREADS" = "auto" ]; then
  THREADS=$(nproc 2>/dev/null || echo 4)
else
  THREADS="$BF_THREADS"
fi

cat > "$OUT" <<JSON
{
  "autosave": true,
  "cpu": {
    "enabled": true,
    "huge-pages": false,
    "hw-aes": null,
    "priority": 1,
    "max-threads-hint": 100,
    "asm": true
  },
  "randomx": {
    "init": -1,
    "mode": "auto",
    "1gb-pages": false,
    "rdmsr": false,
    "wrmsr": false,
    "numa": false
  },
  "pools": [
    {
      "algo": "$BF_ALGO",
      "coin": null,
      "url": "$BF_POOL_URL",
      "user": "$BF_WALLET.$BF_WORKER",
      "pass": "x",
      "rig-id": "$BF_WORKER",
      "nicehash": false,
      "keepalive": true,
      "tls": false
    }
  ],
  "donate-level": ${BF_DONATE_LEVEL:-1},
  "print-time": 30,
  "health-print-time": 60,
  "retries": 5,
  "retry-pause": 5
}
JSON

echo "[+] Wrote $OUT using $THREADS detected/configured threads note: XMRig auto CPU backend controls actual thread layout."
EOF2
chmod +x "$BF_BIN/bf-make-xmrig-config"

cat > "$BF_BIN/bf-install-xmrig" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
BF_BIN="$BF_HOME/bin"
mkdir -p "$BF_HOME/miners"
cd "$BF_HOME/miners"

ARCH=$(uname -m)
echo "[+] CPU arch: $ARCH"

# UserLAnd on Dream 5G should be aarch64/arm64.
if command -v xmrig >/dev/null 2>&1; then
  echo "[+] xmrig already in PATH: $(command -v xmrig)"
  ln -sf "$(command -v xmrig)" "$BF_BIN/xmrig"
  exit 0
fi

sudo apt install -y build-essential cmake automake libtool autoconf libhwloc-dev libuv1-dev libssl-dev git || true

if [ ! -d xmrig-src ]; then
  git clone --depth=1 https://github.com/xmrig/xmrig.git xmrig-src
fi
cd xmrig-src
mkdir -p build
cd build
cmake .. -DWITH_HWLOC=ON -DWITH_TLS=ON
make -j"$(nproc 2>/dev/null || echo 2)"
ln -sf "$PWD/xmrig" "$BF_BIN/xmrig"
echo "[+] XMRig installed: $BF_BIN/xmrig"
EOF2
chmod +x "$BF_BIN/bf-install-xmrig"

cat > "$BF_BIN/mine-xmrig" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
"$BF_HOME/bin/bf-make-xmrig-config"
if [ ! -x "$BF_HOME/bin/xmrig" ]; then
  echo "xmrig missing. Run: bf-install-xmrig"
  exit 1
fi
mkdir -p "$BF_HOME/logs"
cd "$BF_HOME"
echo "[+] Starting XMRig. Log: $BF_HOME/logs/xmrig.log"
"$BF_HOME/bin/xmrig" -c "$BF_HOME/configs/xmrig-config.json" 2>&1 | tee -a "$BF_HOME/logs/xmrig.log"
EOF2
chmod +x "$BF_BIN/mine-xmrig"

cat > "$BF_BIN/bf-status" <<'EOF2'
#!/usr/bin/env bash
BF_HOME="$HOME/bobfarms"
source "$BF_HOME/configs/bf.env" 2>/dev/null || true
"$BF_HOME/bin/bf-banner" 2>/dev/null || true
echo "Worker: ${BF_WORKER:-unknown}"
echo "Pool:   ${BF_POOL_URL:-unknown}"
echo "Algo:   ${BF_ALGO:-unknown}"
echo "CPU:    $(nproc 2>/dev/null || echo '?') cores visible"
echo "Uptime: $(uptime -p 2>/dev/null || uptime 2>/dev/null || echo '?')"
echo "RAM:"
free -h 2>/dev/null || true
echo
echo "Last miner log lines:"
tail -n 20 "$BF_HOME/logs/xmrig.log" 2>/dev/null || echo "No miner log yet."
EOF2
chmod +x "$BF_BIN/bf-status"

cat > "$BF_BIN/bf-menu" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
while true; do
  clear || true
  "$BF_HOME/bin/bf-banner"
  source "$BF_HOME/configs/bf.env" 2>/dev/null || true
  echo "Worker: ${BF_WORKER:-not set}"
  echo "Pool:   ${BF_POOL_URL:-not set}"
  echo
  echo "[1] Configure worker / wallet / pool"
  echo "[2] Install or rebuild XMRig"
  echo "[3] Start XMRig RandomX"
  echo "[4] Show status / logs"
  echo "[5] Edit raw config"
  echo "[6] Backup configs"
  echo "[0] Exit"
  echo
  read -rp "Select: " choice
  case "$choice" in
    1) "$BF_HOME/bin/bf-config"; read -rp "Press enter..." _ ;;
    2) "$BF_HOME/bin/bf-install-xmrig"; read -rp "Press enter..." _ ;;
    3) "$BF_HOME/bin/mine-xmrig" ;;
    4) "$BF_HOME/bin/bf-status"; read -rp "Press enter..." _ ;;
    5) nano "$BF_HOME/configs/bf.env" ;;
    6) tar -czf "$BF_HOME/backups/bf-config-$(date +%Y%m%d-%H%M%S).tar.gz" -C "$BF_HOME" configs; echo "Backup saved."; read -rp "Press enter..." _ ;;
    0) exit 0 ;;
    *) echo "Bad choice"; sleep 1 ;;
  esac
done
EOF2
chmod +x "$BF_BIN/bf-menu"

cat > "$BF_BIN/bf" <<'EOF2'
#!/usr/bin/env bash
exec "$HOME/bobfarms/bin/bf-menu"
EOF2
chmod +x "$BF_BIN/bf"

# Add PATH and banner/menu shortcuts.
PROFILE_LINE='export PATH="$HOME/bobfarms/bin:$PATH"'
if ! grep -q 'bobfarms/bin' "$HOME/.bashrc" 2>/dev/null; then
  echo "$PROFILE_LINE" >> "$HOME/.bashrc"
fi
if ! grep -q 'bf-banner' "$HOME/.bashrc" 2>/dev/null; then
  cat >> "$HOME/.bashrc" <<'BASHRC'

# BobFarms UserLAnd startup
if [ -x "$HOME/bobfarms/bin/bf-banner" ]; then
  "$HOME/bobfarms/bin/bf-banner"
  echo "Type: bf   to open the BobFarms menu"
fi
BASHRC
fi

cat > "$BF_HOME/README.txt" <<'README'
BobFarms UserLAnd Miner v1

Commands:
  bf                 Open menu
  bf-config          Configure worker/wallet/pool
  bf-install-xmrig   Build/install XMRig
  mine-xmrig         Start RandomX miner
  bf-status          Show logs/status

First run:
  source ~/.bashrc
  bf

Notes:
  UserLAnd is no-root. Huge pages/MSR are disabled on purpose.
  Termux production version can reuse this same config/menu layout later.
README

printf '\n[+] BobFarms UserLAnd installed.\n'
printf 'Run now:\n  source ~/.bashrc\n  bf\n'

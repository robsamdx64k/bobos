#!/usr/bin/env bash
set -euo pipefail

BF_HOME="$HOME/bobfarms"
BF_BIN="$BF_HOME/bin"
BF_CONFIG="$BF_HOME/configs"
BF_LOGS="$BF_HOME/logs"
BF_BACKUPS="$BF_HOME/backups"
BF_RUN="$BF_HOME/run"

mkdir -p "$BF_HOME" "$BF_BIN" "$BF_CONFIG" "$BF_LOGS" "$BF_BACKUPS" "$BF_RUN" "$BF_HOME/miners"

clear || true
cat <<'BANNER'
██████╗  ██████╗ ██████╗ ███████╗ █████╗ ██████╗ ███╗   ███╗███████╗
██╔══██╗██╔═══██╗██╔══██╗██╔════╝██╔══██╗██╔══██╗████╗ ████║██╔════╝
██████╔╝██║   ██║██████╔╝█████╗  ███████║██████╔╝██╔████╔██║███████╗
██╔══██╗██║   ██║██╔══██╗██╔══╝  ██╔══██║██╔══██╗██║╚██╔╝██║╚════██║
██████╔╝╚██████╔╝██████╔╝██║     ██║  ██║██║  ██║██║ ╚═╝ ██║███████║
╚═════╝  ╚═════╝ ╚═════╝ ╚═╝     ╚═╝  ╚═╝╚═╝  ╚═╝╚═╝     ╚═╝╚══════╝
                  USERLAND MINER v2 — BACKGROUND MODE
BANNER

printf '\n[+] Installing base packages...\n'
if command -v sudo >/dev/null 2>&1; then
  sudo apt update || true
  sudo apt install -y curl wget nano jq git screen tmux htop procps ca-certificates tar gzip psmisc || true
else
  apt update || true
  apt install -y curl wget nano jq git screen tmux htop procps ca-certificates tar gzip psmisc || true
fi

if [ ! -f "$BF_CONFIG/bf.env" ]; then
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
else
  echo "[+] Keeping existing config: $BF_CONFIG/bf.env"
fi

cat > "$BF_CONFIG/presets.json" <<'JSON'
{
  "presets": [
    { "name": "Zephyr HeroMiners US2", "algo": "rx/0", "pool": "us2.zephyr.herominers.com:1123", "miner": "xmrig" },
    { "name": "Zephyr HeroMiners US", "algo": "rx/0", "pool": "us.zephyr.herominers.com:1123", "miner": "xmrig" },
    { "name": "BobFarms Tari/XTM Proxy", "algo": "rx/0", "pool": "CHANGE_ME_TARI_PROXY:3333", "miner": "xmrig" },
    { "name": "Custom RandomX Pool", "algo": "rx/0", "pool": "pool.example.com:3333", "miner": "xmrig" }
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
ENV_FILE="$BF_HOME/configs/bf.env"
[ -f "$ENV_FILE" ] && source "$ENV_FILE"

BF_WORKER="${BF_WORKER:-BF001}"
BF_WALLET="${BF_WALLET:-CHANGE_ME_WALLET}"
BF_POOL_URL="${BF_POOL_URL:-CHANGE_ME_POOL:PORT}"
BF_ALGO="${BF_ALGO:-rx/0}"
BF_THREADS="${BF_THREADS:-auto}"
BF_DONATE_LEVEL="${BF_DONATE_LEVEL:-1}"
BF_API_URL="${BF_API_URL:-}"

echo "BobFarms config setup"
read -rp "Worker name [$BF_WORKER]: " worker
read -rp "Wallet [$BF_WALLET]: " wallet
read -rp "Pool URL host:port [$BF_POOL_URL]: " pool
read -rp "Algo [$BF_ALGO]: " algo
read -rp "Threads, use auto or number [$BF_THREADS]: " threads
read -rp "Donate level [$BF_DONATE_LEVEL]: " donate

BF_WORKER="${worker:-$BF_WORKER}"
BF_WALLET="${wallet:-$BF_WALLET}"
BF_POOL_URL="${pool:-$BF_POOL_URL}"
BF_ALGO="${algo:-$BF_ALGO}"
BF_THREADS="${threads:-$BF_THREADS}"
BF_DONATE_LEVEL="${donate:-$BF_DONATE_LEVEL}"

cat > "$ENV_FILE" <<ENV
# BobFarms UserLAnd config
BF_WORKER="$BF_WORKER"
BF_WALLET="$BF_WALLET"
BF_POOL_URL="$BF_POOL_URL"
BF_THREADS="$BF_THREADS"
BF_ALGO="$BF_ALGO"
BF_DONATE_LEVEL="$BF_DONATE_LEVEL"
BF_API_URL="$BF_API_URL"
ENV

echo "[+] Saved $ENV_FILE"
EOF2
chmod +x "$BF_BIN/bf-config"

cat > "$BF_BIN/bf-presets" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
ENV_FILE="$BF_HOME/configs/bf.env"
PRESETS="$BF_HOME/configs/presets.json"
source "$ENV_FILE"

echo "BobFarms pool presets"
jq -r '.presets | to_entries[] | "[\(.key+1)] \(.value.name) — \(.value.pool)"' "$PRESETS"
echo "[0] Cancel"
read -rp "Select preset: " n
[ "$n" = "0" ] && exit 0
idx=$((n-1))
name=$(jq -r ".presets[$idx].name" "$PRESETS")
pool=$(jq -r ".presets[$idx].pool" "$PRESETS")
algo=$(jq -r ".presets[$idx].algo" "$PRESETS")
[ "$pool" = "null" ] && echo "Bad preset" && exit 1

python3 - "$ENV_FILE" "$pool" "$algo" <<'PY'
import sys, pathlib
path=pathlib.Path(sys.argv[1]); pool=sys.argv[2]; algo=sys.argv[3]
lines=path.read_text().splitlines()
out=[]
seen_pool=seen_algo=False
for line in lines:
    if line.startswith('BF_POOL_URL='):
        out.append(f'BF_POOL_URL="{pool}"'); seen_pool=True
    elif line.startswith('BF_ALGO='):
        out.append(f'BF_ALGO="{algo}"'); seen_algo=True
    else:
        out.append(line)
if not seen_pool: out.append(f'BF_POOL_URL="{pool}"')
if not seen_algo: out.append(f'BF_ALGO="{algo}"')
path.write_text('\n'.join(out)+'\n')
PY

echo "[+] Applied preset: $name"
echo "[+] Pool: $pool"
EOF2
chmod +x "$BF_BIN/bf-presets"

cat > "$BF_BIN/bf-make-xmrig-config" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
source "$BF_HOME/configs/bf.env"
OUT="$BF_HOME/configs/xmrig-config.json"

if [ "${BF_THREADS:-auto}" = "auto" ]; then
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

echo "[+] CPU arch: $(uname -m)"
if command -v xmrig >/dev/null 2>&1; then
  echo "[+] xmrig already in PATH: $(command -v xmrig)"
  ln -sf "$(command -v xmrig)" "$BF_BIN/xmrig"
  exit 0
fi

if command -v sudo >/dev/null 2>&1; then
  sudo apt install -y build-essential cmake automake libtool autoconf libhwloc-dev libuv1-dev libssl-dev git || true
else
  apt install -y build-essential cmake automake libtool autoconf libhwloc-dev libuv1-dev libssl-dev git || true
fi

if [ ! -d xmrig-src ]; then
  git clone --depth=1 https://github.com/xmrig/xmrig.git xmrig-src
fi
cd xmrig-src
git pull --ff-only || true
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
echo "[+] Starting XMRig foreground. Log: $BF_HOME/logs/xmrig.log"
"$BF_HOME/bin/xmrig" -c "$BF_HOME/configs/xmrig-config.json" 2>&1 | tee -a "$BF_HOME/logs/xmrig.log"
EOF2
chmod +x "$BF_BIN/mine-xmrig"

cat > "$BF_BIN/bf-start" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
PID_FILE="$BF_HOME/run/xmrig.pid"
LOG_FILE="$BF_HOME/logs/xmrig.log"
mkdir -p "$BF_HOME/run" "$BF_HOME/logs"

if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "[!] XMRig already running. PID: $(cat "$PID_FILE")"
  exit 0
fi

"$BF_HOME/bin/bf-make-xmrig-config"
if [ ! -x "$BF_HOME/bin/xmrig" ]; then
  echo "xmrig missing. Run: bf-install-xmrig"
  exit 1
fi

cd "$BF_HOME"
nohup "$BF_HOME/bin/xmrig" -c "$BF_HOME/configs/xmrig-config.json" >> "$LOG_FILE" 2>&1 &
echo $! > "$PID_FILE"
echo "[+] XMRig started in background. PID: $(cat "$PID_FILE")"
echo "[+] Log: $LOG_FILE"
EOF2
chmod +x "$BF_BIN/bf-start"

cat > "$BF_BIN/bf-stop" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
PID_FILE="$BF_HOME/run/xmrig.pid"
if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  kill "$(cat "$PID_FILE")" || true
  sleep 2
  if kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
    kill -9 "$(cat "$PID_FILE")" || true
  fi
  rm -f "$PID_FILE"
  echo "[+] XMRig stopped."
else
  pkill -f "$BF_HOME/bin/xmrig" 2>/dev/null || true
  rm -f "$PID_FILE"
  echo "[+] No BobFarms XMRig PID was running. Cleaned up."
fi
EOF2
chmod +x "$BF_BIN/bf-stop"

cat > "$BF_BIN/bf-restart" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
"$HOME/bobfarms/bin/bf-stop" || true
sleep 2
"$HOME/bobfarms/bin/bf-start"
EOF2
chmod +x "$BF_BIN/bf-restart"

cat > "$BF_BIN/bf-log" <<'EOF2'
#!/usr/bin/env bash
LOG="$HOME/bobfarms/logs/xmrig.log"
touch "$LOG"
tail -f "$LOG"
EOF2
chmod +x "$BF_BIN/bf-log"

cat > "$BF_BIN/bf-ps" <<'EOF2'
#!/usr/bin/env bash
BF_HOME="$HOME/bobfarms"
PID_FILE="$BF_HOME/run/xmrig.pid"
"$BF_HOME/bin/bf-banner" 2>/dev/null || true
if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE")" 2>/dev/null; then
  echo "XMRig: RUNNING pid=$(cat "$PID_FILE")"
else
  echo "XMRig: STOPPED"
fi
pgrep -af xmrig || true
EOF2
chmod +x "$BF_BIN/bf-ps"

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
if [ -f "$BF_HOME/run/xmrig.pid" ] && kill -0 "$(cat "$BF_HOME/run/xmrig.pid")" 2>/dev/null; then
  echo "Miner:  RUNNING pid=$(cat "$BF_HOME/run/xmrig.pid")"
else
  echo "Miner:  STOPPED"
fi
echo "RAM:"
free -h 2>/dev/null || true
echo
echo "Last miner log lines:"
tail -n 25 "$BF_HOME/logs/xmrig.log" 2>/dev/null || echo "No miner log yet."
EOF2
chmod +x "$BF_BIN/bf-status"

cat > "$BF_BIN/bf-watchdog" <<'EOF2'
#!/usr/bin/env bash
set -euo pipefail
BF_HOME="$HOME/bobfarms"
PID_FILE="$BF_HOME/run/xmrig.pid"
while true; do
  if [ ! -f "$PID_FILE" ] || ! kill -0 "$(cat "$PID_FILE" 2>/dev/null)" 2>/dev/null; then
    echo "[$(date)] watchdog restarting xmrig" >> "$BF_HOME/logs/watchdog.log"
    "$BF_HOME/bin/bf-start" >> "$BF_HOME/logs/watchdog.log" 2>&1 || true
  fi
  sleep 60
done
EOF2
chmod +x "$BF_BIN/bf-watchdog"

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
  echo "[2] Apply pool preset"
  echo "[3] Install or rebuild XMRig"
  echo "[4] Start XMRig foreground"
  echo "[5] Start miner background"
  echo "[6] Stop miner"
  echo "[7] Restart miner"
  echo "[8] Show status / logs"
  echo "[9] Live log"
  echo "[10] Edit raw config"
  echo "[11] Backup configs"
  echo "[0] Exit"
  echo
  read -rp "Select: " choice
  case "$choice" in
    1) "$BF_HOME/bin/bf-config"; read -rp "Press enter..." _ ;;
    2) "$BF_HOME/bin/bf-presets"; read -rp "Press enter..." _ ;;
    3) "$BF_HOME/bin/bf-install-xmrig"; read -rp "Press enter..." _ ;;
    4) "$BF_HOME/bin/mine-xmrig" ;;
    5) "$BF_HOME/bin/bf-start"; read -rp "Press enter..." _ ;;
    6) "$BF_HOME/bin/bf-stop"; read -rp "Press enter..." _ ;;
    7) "$BF_HOME/bin/bf-restart"; read -rp "Press enter..." _ ;;
    8) "$BF_HOME/bin/bf-status"; read -rp "Press enter..." _ ;;
    9) "$BF_HOME/bin/bf-log" ;;
    10) nano "$BF_HOME/configs/bf.env" ;;
    11) tar -czf "$BF_HOME/backups/bf-config-$(date +%Y%m%d-%H%M%S).tar.gz" -C "$BF_HOME" configs; echo "Backup saved."; read -rp "Press enter..." _ ;;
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
BobFarms UserLAnd Miner v2

Commands:
  bf                 Open menu
  bf-config          Configure worker/wallet/pool
  bf-presets         Apply pool preset
  bf-install-xmrig   Build/install XMRig
  mine-xmrig         Start XMRig in foreground
  bf-start           Start XMRig in background
  bf-stop            Stop background XMRig
  bf-restart         Restart background XMRig
  bf-log             Live miner log
  bf-status          Show logs/status
  bf-ps              Show miner process
  bf-watchdog        Restart miner if it dies; run in screen/tmux if wanted

First run:
  source ~/.bashrc
  bf

Notes:
  UserLAnd is no-root. Huge pages/MSR are disabled on purpose.
  v2 keeps your existing bf.env instead of wiping worker/wallet/pool.
README

printf '\n[+] BobFarms UserLAnd v2 installed. Existing config was preserved if present.\n'
printf 'Run now:\n  source ~/.bashrc\n  bf\n'

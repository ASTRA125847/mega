#!/usr/bin/env bash
# MEGA ORGY :: launcher  (Kali / Termux)
set -u
cd "$(dirname "$0")" 2>/dev/null || true
PORT="${PORT:-8080}"

b=$'\033[1m'; g=$'\033[92m'; y=$'\033[93m'; c=$'\033[96m'
r=$'\033[91m'; d=$'\033[90m'; m=$'\033[95m'; x=$'\033[0m'

have() { command -v "$1" >/dev/null 2>&1; }

clear 2>/dev/null
printf '%s\n' "${m}${b}  MEGA ORGY  ::  capture server${x}"
printf '%s\n\n' "${d}  Kali / Termux launcher${x}"

if ! have python3; then
  printf '%s\n' "${r}  python3 missing.${x}"
  printf '%s\n' "  Kali  : sudo apt install -y python3"
  printf '%s\n' "  Termux: pkg install -y python3"
  exit 1
fi
[ -f index.html ] || { printf '%s\n' "${r}  index.html not found in this folder.${x}"; exit 1; }
[ -f server.py  ] || { printf '%s\n' "${r}  server.py not found in this folder.${x}"; exit 1; }

lan_ip() {
  ip -4 addr show scope global 2>/dev/null | grep -oP 'inet \K[\d.]+' | head -1
}
[ -z "$(lan_ip 2>/dev/null)" ] && lan_ip() { ifconfig 2>/dev/null | grep -oP 'inet \K[\d.]+' | grep -v '127.0.0.1' | head -1; }

printf '%s\n' "  How do you want to host?"
printf '%s\n' "  ${c}1${x}) localhost only   ${d}http://127.0.0.1:${PORT}${x}"
printf '%s\n' "  ${c}2${x}) LAN 0.0.0.0      ${d}same wifi / hotspot${x}"
printf '%s\n' "  ${c}3${x}) Cloudflare link  ${d}public https, auto-download${x}"
printf '%s\n' "  ${c}4${x}) change port"
printf '  > '
read -r CH

if [ "$CH" = "4" ]; then
  printf '  port > '
  read -r PORT
  [ -n "$PORT" ] || PORT=8080
  exec env PORT="$PORT" "$0"
fi

case "$CH" in
  2) HOST=0.0.0.0 ;;
  *) HOST=127.0.0.1 ;;
esac

cleanup() {
  [ -n "${SRV:-}" ] && kill "$SRV" 2>/dev/null
  [ -n "${TUN:-}" ] && kill "$TUN" 2>/dev/null
  printf '\n%s\n' "${d}  stopped.${x}"
  exit 0
}
trap cleanup INT TERM

printf '\n'
HOST="$HOST" PORT="$PORT" python3 server.py &
SRV=$!
sleep 1

if [ "$CH" = "2" ]; then
  IP="$(lan_ip)"
  printf '%s\n' "${g}  LAN URL: http://${IP:-<your-ip>}:${PORT}/${x}"
  printf '%s\n' "${d}  share on same wifi. geolocation needs https on some devices.${x}"
else
  printf '%s\n' "${g}  local URL: http://127.0.0.1:${PORT}/${x}"
fi

if [ "$CH" = "3" ]; then
  CF=./cloudflared
  if [ ! -x "$CF" ]; then
    if have cloudflared; then CF="$(command -v cloudflared)"; fi
  fi
  if [ ! -x "$CF" ]; then
    case "$(uname -m)" in
      x86_64|amd64) A=amd64 ;;
      aarch64|arm64) A=arm64 ;;
      armv7l|armv8l|arm) A=arm ;;
      *) A=amd64 ;;
    esac
    printf '%s\n' "${y}  cloudflared not found - downloading (linux-${A})...${x}"
    URL="https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-${A}"
    if have curl; then curl -fsSL -o "$CF" "$URL"; else wget -qO "$CF" "$URL"; fi
    chmod +x "$CF" 2>/dev/null
    if [ ! -x "$CF" ]; then
      printf '%s\n' "${r}  download failed. install manually:${x}"
      printf '%s\n' "  pkg install cloudflared   # or apt install cloudflared"
      printf '%s\n' "${d}  running on localhost only.${x}"
    fi
  fi
  if [ -x "$CF" ]; then
    printf '%s\n' "${y}  opening cloudflare tunnel...${x}"
    : > cf.log
    "$CF" tunnel --url "http://127.0.0.1:${PORT}" --no-autoupdate >cf.log 2>&1 &
    TUN=$!
    LINK=''
    for _ in $(seq 1 40); do
      sleep 1
      LINK="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' cf.log | head -1)"
      [ -n "$LINK" ] && break
      kill -0 "$TUN" 2>/dev/null || break
    done
    printf '\n'
    if [ -n "$LINK" ]; then
      printf '%s\n' "${b}  SHARE THIS LINK:${x}"
      printf '%s\n' "${c}  ${LINK}${x}"
    else
      printf '%s\n' "${r}  no public link. see cf.log${x}"
    fi
  fi
fi

printf '\n%s\n' "${d}  waiting for registrations... Ctrl+C to stop${x}"
printf '%s\n' "${d}  captures land in ./captures/${x}"
wait "$SRV"
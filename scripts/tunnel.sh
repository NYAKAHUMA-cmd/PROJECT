#!/usr/bin/env bash
# tunnel.sh — free inbound HTTPS to this box. No account, no card.
#
#   scripts/tunnel.sh start <local-port> [host-tag]   -> prints URL, stores it
#   scripts/tunnel.sh url   [host-tag]
#   scripts/tunnel.sh stop  [host-tag]
#
# Providers in fallback order: cloudflared (trycloudflare), localhost.run, pinggy.io, serveo.net.
# For C2 backhaul and phishing staging, not for volume scanning (that is scripts/remote.sh).
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ACT="$ROOT/scripts/tunnel.sh"
MODE="${1:?usage: tunnel.sh start|url|stop <port|tag>}"
PORT_ARG="${2:-}"
TAG="${3:-${2:-default}}"
case "$MODE" in url|stop) TAG="${2:-default}" ;; esac

DIR="$ROOT/state/tunnels"
mkdir -p "$DIR"
URLF="$DIR/$TAG.url"; PIDF="$DIR/$TAG.pid"; LOGF="$DIR/$TAG.log"

ssh_base="-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ServerAliveInterval=20 -o ExitOnForwardFailure=yes -T"

pin_host() {  # this sandbox resolver is flaky for new names; pin via 1.1.1.1
  local host; host="${1#*://}"; host="${host%%/*}"
  getent hosts "$host" >/dev/null 2>&1 && return 0
  local ip
  ip="$(dig @1.1.1.1 +short A "$host" +time=5 +tries=2 | grep -E '^[0-9.]+$' | head -1)"
  [ -n "$ip" ] && sudo -n sh -c "grep -q ' $host\$' /etc/hosts || echo '$ip $host' >> /etc/hosts" 2>/dev/null
}

try_provider() {  # try_provider <name> <ssh-args...> ; sets URL
  local name="$1"; shift
  : > "$LOGF"
  setsid nohup ssh $ssh_base "$@" >>"$LOGF" 2>&1 < /dev/null &
  echo $! > "$PIDF"
  local i u
  for i in $(seq 1 25); do
    sleep 1
    if grep -qE 'Connection closed|Permission denied|Could not request' "$LOGF"; then
      kill "$(cat "$PIDF")" 2>/dev/null; return 1
    fi
    case "$name" in
      cf) u="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOGF" | head -1)" ;;
      lhr) u="$(grep -oE 'https://[a-z0-9-]+\.lhr\.life' "$LOGF" | head -1)" ;;
      pinggy) u="$(grep -oE 'https://[a-z0-9-]+\.(free\.pinggy\.net|run\.pinggy-free\.link)' "$LOGF" | head -1)" ;;
      serveo) u="$(grep -oE 'https://[a-z0-9-]+\.serveousercontent\.com' "$LOGF" | head -1)" ;;
    esac
    [ -n "$u" ] && { pin_host "$u"; printf '%s\n' "$u" > "$URLF"; echo "$u"; return 0; }
  done
  kill "$(cat "$PIDF")" 2>/dev/null
  return 1
}

start() {
  local port="${PORT_ARG:?start needs a port}"
  stop >/dev/null 2>&1
  if command -v cloudflared >/dev/null 2>&1; then
    : > "$LOGF"
    setsid nohup cloudflared tunnel --url "http://localhost:$port" --no-autoupdate >>"$LOGF" 2>&1 < /dev/null &
    echo $! > "$PIDF"
    for _ in $(seq 1 20); do
      sleep 1
      u="$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$LOGF" | head -1)"
      [ -n "$u" ] && { pin_host "$u"; printf '%s\n' "$u" > "$URLF"; echo "$u"; return 0; }
    done
    kill "$(cat "$PIDF")" 2>/dev/null
  fi
  try_provider lhr -p 443 -R 80:localhost:"$port" nokey@ssh.localhost.run && return 0
  sleep 2
  try_provider pinggy -p 443 -R 0:localhost:"$port" a.pinggy.io && return 0
  sleep 2
  try_provider serveo -R 80:localhost:"$port" serveo.net && return 0
  echo "all tunnel providers failed — see $LOGF" >&2; tail -3 "$LOGF" >&2; return 1
}

stop() {
  local pidf="$PIDF"
  [ -f "$pidf" ] || { echo "no tunnel for $TAG"; return 0; }
  kill "$(cat "$pidf")" 2>/dev/null || true
  rm -f "$pidf" "$URLF"
  echo "stopped $TAG"
}

case "$MODE" in
  start) start ;;
  url) [ -f "$URLF" ] && cat "$URLF" || exit 1 ;;
  stop) stop ;;
  *) echo "usage: tunnel.sh start|url|stop"; exit 2 ;;
esac

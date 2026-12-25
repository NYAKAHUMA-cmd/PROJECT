#!/usr/bin/env bash
# rr.sh — fetch a URL through the redirector, so the target sees Cloudflare, not the origin.
#   scripts/rr.sh https://target.example/path
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
U="${1:?usage: rr.sh <url>}"
RRF="$ROOT/state/redirector.url"
[ -f "$RRF" ] || { echo "no redirector: scripts/deploy.sh proxy" >&2; exit 1; }
RR="$(cat "$RRF")"
shift
exec curl -sS --max-time 45 "$@" "${RR%/}/${U}"

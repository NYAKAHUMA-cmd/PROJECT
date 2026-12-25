#!/usr/bin/env bash
# deploy.sh — ship the redirector. Needs one free Cloudflare login (no card, no purchase).
#   scripts/deploy.sh proxy
#   UPSTREAM=https://abc.lhr.life scripts/deploy.sh c2
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
MODE="${1:-proxy}"
UP="${UPSTREAM:-}"
cd "$ROOT/infra/worker"

if ! npx --yes wrangler whoami >/dev/null 2>&1; then
  echo "not logged in — run: npx wrangler login   (browser, free account)"
  exit 1
fi

NAME="rr-$(echo "${MODE}-${UP}" | tr -c 'a-z0-9' '-' | cut -c1-40 | sed 's/-$//')"
npx --yes wrangler deploy --name "$NAME" --var "MODE:$MODE" --var "UPSTREAM:$UP" 2>&1 | tee /tmp/opencode/wrangler.log | tail -5

URL="$(grep -oE 'https://[a-z0-9.-]+\.workers\.dev' /tmp/opencode/wrangler.log | head -1)"
[ -n "$URL" ] || { echo "deployed but URL not found in output"; exit 1; }
mkdir -p "$ROOT/state"
printf '%s\n' "$URL" > "$ROOT/state/redirector.url"
echo "redirector: $URL  (mode $MODE)"
[ "$MODE" = proxy ] && echo "usage: curl \"$URL/https://target.example/path\""

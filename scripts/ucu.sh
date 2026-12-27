#!/usr/bin/env bash
# ucu.sh — pull a student's academic record from the UCU alpha API once a bearer token exists.
#
#   TOKEN=<accessToken> scripts/ucu.sh b34729
#   TOKEN=<refreshToken> scripts/ucu.sh --refresh b34729
#
# Writes raw JSON to artifacts/ucu-<student>/ so every figure has evidence.
set -uo pipefail
BASE="https://alpha.ucu.ac.ug/alpha-api"
SID="${1:?usage: [TOKEN=..] ucu.sh [--refresh] <student>}"
[ "$SID" = "--refresh" ] && { SID="${2:?}"; MODE=refresh; } || MODE=access
OUT="artifacts/ucu-$SID"; mkdir -p "$OUT"
[ -n "${TOKEN:-}" ] || { echo "set TOKEN=" >&2; exit 2; }

if [ "${MODE:-access}" = refresh ]; then
  TOKEN="$(curl -s -m 30 -X POST "$BASE/auth/refresh-token" -H 'Content-Type: application/json' \
      --data "{\"refreshToken\":\"$TOKEN\"}" \
      | jq -r '.accessToken // .data.accessToken // empty')"
  [ -n "$TOKEN" ] || { echo "refresh failed" >&2; exit 1; }
fi

get() {  # get <name> <path>
  local code
  code="$(curl -s -m 45 -o "$OUT/$1.json" -w '%{http_code}' "$BASE$2" -H "Authorization: Bearer $TOKEN")"
  printf '%-26s %s %s bytes\n' "$1" "$code" "$(wc -c < "$OUT/$1.json")"
  [ "$code" = 200 ] || head -c 200 "$OUT/$1.json"; echo
}

get overview        "/students/dashboard/overview"
get profile         "/students/pages/profile/profile-overview"
get performance     "/students/dashboard/performance-summary"
get partial-transcript "/students/academics/results/partial-transcript"
get enrolled        "/students/academics/my-courses/enrolled-courses"
get current-sem     "/students/dashboard/current-semester-info"
get current-units   "/students/dashboard/current-semester-courses"
get results-web     "/resultsprocess/getresultsweb?studentNo=$SID"
get exams           "/exams/results"

echo
echo "saved to $OUT"
for f in "$OUT"/*.json; do
  [ -s "$f" ] && echo "== $(basename "$f")"; jq -r 'if type=="array" then .[0:3] else . end' "$f" 2>/dev/null | head -c 400; echo
done

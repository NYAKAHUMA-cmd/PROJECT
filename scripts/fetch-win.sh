#!/usr/bin/env bash
# fetch-win.sh — pull the Windows-side toolkit into ~/tools/win (release assets, free).
# These are copied to a target, not run here. Idempotent; skips what exists.
set -uo pipefail
D="$HOME/tools/win"
mkdir -p "$D"
fails=0

get() {  # get <name> <repo> <pattern> [inner]
  local name="$1" repo="$2" pat="$3" inner="${4:-}"
  [ -e "$D/$name" ] && { echo "have $name"; return 0; }
  local t; t="$(mktemp -d)"
  if ! gh release download --repo "$repo" --pattern "$pat" --dir "$t" --clobber >/dev/null 2>&1; then
    echo "MISS $name ($repo/$pat)"; fails=$((fails+1)); rm -rf "$t"; return 1
  fi
  local f; f="$(find "$t" -type f | head -1)"
  case "$f" in
    *.zip) unzip -oq "$f" -d "$t/x" 2>/dev/null || unzip -oq "$f" -d "$t" 2>/dev/null ;;
    *.tar.gz|*.tgz) tar xf "$f" -C "$t" 2>/dev/null ;;
  esac
  local got
  if [ -n "$inner" ]; then got="$(find "$t" -type f -name "$inner*" | head -1)"; else got="$f"; fi
  if [ -n "$got" ]; then
    case "$got" in
      *.zip) unzip -oq "$got" -d "$D/${name%.zip}"; echo "got $name (extracted)" ;;
      *) cp -f "$got" "$D/$name"; echo "got $name" ;;
    esac
  else echo "MISS $name (extract)"; fails=$((fails+1)); fi
  rm -rf "$t"
}

getfrom() {  # getfrom <name> <repo> <branch-path>
  local name="$1" repo="$2" path="$3"
  [ -e "$D/$name" ] && { echo "have $name"; return 0; }
  local t; t="$(mktemp -d)"
  gh api "repos/$repo/contents/$path" -q .download_url 2>/dev/null | xargs -r curl -sSL -o "$D/$name" &&
    { echo "got $name"; rm -rf "$t"; return 0; }
  echo "MISS $name ($repo:$path)"; fails=$((fails+1)); rm -rf "$t"; return 1
}

# GhostPack/NetSPI tools have no release assets; SharpCollection carries nightly builds
getfrom Rubeus.exe      Flangvik/SharpCollection "NetFramework_4.0_Any/Rubeus.exe"
getfrom Seatbelt.exe    Flangvik/SharpCollection "NetFramework_4.0_Any/Seatbelt.exe"
getfrom SharpGPOAbuse.exe Flangvik/SharpCollection "NetFramework_4.0_Any/SharpGPOAbuse.exe"

get mimikatz.zip        gentilkiwi/mimikatz        "mimikatz_trunk.zip"
get SharpHound.zip      SpecterOps/SharpHound      "SharpHound_v*.zip"
getfrom PowerUpSQL.ps1  NetSPI/PowerUpSQL          "PowerUpSQL.ps1"
get GodPotato.exe       BeichenDream/GodPotato     "GodPotato-NET4.exe"
get SigmaPotato.exe     tylerdotrar/SigmaPotato    "SigmaPotato.exe"
get winPEASx64.exe      peass-ng/PEASS-ng          "winPEASx64.exe"
get linpeas.sh          peass-ng/PEASS-ng          "linpeas.sh"
get pspy64              DominicBreuker/pspy        "pspy64"
get ysoserial.jar       frohoff/ysoserial          "ysoserial-all.jar"
get SharpSCCM.exe       Mayyhem/SharpSCCM          "SharpSCCM.exe"

echo
echo "in $D:"; ls -1 "$D" 2>/dev/null | sed 's/^/  /'
echo "missing: $fails"

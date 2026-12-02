#!/usr/bin/env bash
# Welche Plattformen sind fuer eine App schon veroeffentlicht? Massstab ist, was die Anlage
# unter /apps anbietet (Katalog https://pbx.rosenweg4303.ch/api/apps/index.json, je App
# liste[].paket und downloads[].plattform/version). Rueckfall, wenn der Katalog nicht
# lesbar ist: die Dateinamen (Assets) des GitHub-Releases (.apk, .deb, .exe, .dmg, .ipa, web).
# Ist auch das unklar, steht "unklar" (der Aufrufer baut dann).
# Aufgerufen vom Job "version" in .github/workflows/app.yml; getestet in
# werkzeug/test/veroeffentlichte-plattformen-test.sh (ohne CI, ohne Netz).
#
#   --paket ID       Kennung der App (liste[].paket), Pflicht
#   --katalog DATEI  heruntergeladene index.json (fehlt, leer oder kein JSON = nicht erreichbar)
#   --version X.Y.Z  die neue Version; dann kommt neuer=ja|nein|unklar dazu (neuer als angeboten=?)
#   --assets DATEI   Dateinamen des GitHub-Releases, einer je Zeile (leer oder fehlt = unbekannt)
# Ausgabe (name=wert): linux= android= windows= macos= ios= web=  je ja|nein|unklar
#   quelle=katalog|release|keine
#   angeboten=<niedrigste Version unter /apps ueber die angebotenen Plattformen, sonst leer>
# Der Katalog kennt nur linux (linux-deb), android, windows, macos. ios und web beurteilt nur
# das Release; ohne Release-Dateien zaehlen sie bei lesbarem Katalog als "ja" (nicht erzwingen).
set -euo pipefail

paket=""; katalog=""; assets=""; version=""
while [ $# -gt 0 ]; do
  case "$1" in
    --paket) paket="${2:?--paket braucht einen Wert}"; shift 2 ;;
    --katalog) katalog="${2:-}"; shift 2 ;;
    --assets) assets="${2:-}"; shift 2 ;;
    --version) version="${2:-}"; shift 2 ;;
    *) echo "unbekannte Option: $1" >&2; exit 2 ;;
  esac
done
[ -n "$paket" ] || { echo "--paket fehlt" >&2; exit 2; }

plattformen="linux android windows macos ios web"
quelle=keine; angeboten=""
declare -A ist
for p in $plattformen; do ist[$p]=unklar; done

katalog_ok=false
if [ -n "$katalog" ] && [ -s "$katalog" ] && jq -e '.liste | type == "array"' "$katalog" >/dev/null 2>&1; then
  katalog_ok=true
fi
assets_ok=false
[ -n "$assets" ] && [ -s "$assets" ] && grep -q '[^[:space:]]' "$assets" && assets_ok=true

assets_hat() { # Plattform -> 0, wenn ein Dateiname passt
  case "$1" in
    android) grep -qiE '\.apk$' "$assets" ;;
    linux) grep -qiE '\.deb$' "$assets" ;;
    windows) grep -qiE '\.(exe|msi)$' "$assets" ;;
    macos) grep -qiE '\.dmg$' "$assets" ;;
    ios) grep -qiE '(\.ipa$|ios)' "$assets" ;;
    web) grep -qiE '(^|[-_.])web([-_.]|$)' "$assets" ;;
  esac
}

if [ "$katalog_ok" = true ]; then
  quelle=katalog
  for p in linux android windows macos; do
    pk=$p; [ "$p" = linux ] && pk=linux-deb
    v=$(jq -r --arg paket "$paket" --arg pk "$pk" \
      '[.liste[] | select(.paket == $paket) | .downloads[]? | select(.plattform == $pk) | .version][0] // empty' "$katalog")
    if [ -n "$v" ]; then
      ist[$p]=ja
      if [ -z "$angeboten" ] || [ "$(printf '%s\n%s\n' "$v" "$angeboten" | sort -V | head -n 1)" = "$v" ]; then angeboten=$v; fi
    else ist[$p]=nein; fi
  done
  for p in ios web; do
    if [ "$assets_ok" = true ]; then assets_hat "$p" && ist[$p]=ja || ist[$p]=nein; else ist[$p]=ja; fi
  done
elif [ "$assets_ok" = true ]; then
  quelle=release
  for p in $plattformen; do assets_hat "$p" && ist[$p]=ja || ist[$p]=nein; done
fi

for p in $plattformen; do echo "$p=${ist[$p]}"; done
echo "quelle=$quelle"
echo "angeboten=$angeboten"
if [ -n "$version" ]; then
  if [ "$quelle" != katalog ]; then echo "neuer=unklar"
  elif [ -z "$angeboten" ]; then echo "neuer=ja"   # App oder Plattformen fehlen unter /apps
  elif [ "$version" != "$angeboten" ] && [ "$(printf '%s\n%s\n' "$version" "$angeboten" | sort -V | tail -n 1)" = "$version" ]; then echo "neuer=ja"
  else echo "neuer=nein"; fi
fi

#!/usr/bin/env bash
# Tests fuer werkzeug/veroeffentlichte-plattformen.sh (ohne Netz, mit festen Katalogen).
#   werkzeug/test/veroeffentlichte-plattformen-test.sh
set -uo pipefail
hier=$(cd "$(dirname "$0")" && pwd)
skript="$hier/../veroeffentlichte-plattformen.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fehler=0; n=0

katalog="$tmp/index.json"
cat >"$tmp/index.json" <<'JSON'
{"liste":[
 {"paket":"ch.x.voll","downloads":[
   {"plattform":"android","version":"1.0.5"},{"plattform":"linux-deb","version":"1.0.5"},
   {"plattform":"macos","version":"1.0.4"},{"plattform":"windows","version":"1.0.5"}]},
 {"paket":"ch.x.nuran","downloads":[{"plattform":"android","version":"1.0.1"}]},
 {"paket":"ch.x.leer","downloads":[]}
],"apps":[]}
JSON
echo 'nicht json <html>' >"$tmp/kaputt.json"; : >"$tmp/leer.json"
printf 'app-1.0.1.apk\napp_1.0.1-2_amd64.deb\n' >"$tmp/a-nur-apk-deb"
printf 'app-1.0.1.apk\napp_1.0.1_amd64.deb\nApp-1.0.1-Setup.exe\nApp-1.0.1.dmg\nApp-ios-1.0.1.ipa\napp-web-1.0.1.zip\n' >"$tmp/a-voll"
: >"$tmp/a-leer"

# pruefe NAME "ERWARTET" Optionen...   ERWARTET: "plat=wert ..." (nur diese Zeilen werden verglichen)
pruefe() {
  local name=$1 erwartet=$2 aus soll z; shift 2
  aus=$("$skript" "$@") || { echo "FEHLER  $name: Skript scheitert"; fehler=$((fehler+1)); return; }
  n=$((n+1)); soll=""
  for z in $erwartet; do grep -qx "$z" <<<"$aus" || soll="$soll $z"; done
  if [ -z "$soll" ]; then echo "ok      $name"; else echo "FEHLER  $name: fehlt:$soll"; sed 's/^/          /' <<<"$aus"; fehler=$((fehler+1)); fi
}

pruefe "Katalog: alle Plattformen da"      "linux=ja android=ja windows=ja macos=ja quelle=katalog angeboten=1.0.4" --paket ch.x.voll --katalog "$katalog"
pruefe "Katalog: nur Android"              "linux=nein android=ja windows=nein macos=nein quelle=katalog angeboten=1.0.1" --paket ch.x.nuran --katalog "$katalog"
pruefe "Katalog: App ohne Downloads"       "linux=nein android=nein windows=nein macos=nein angeboten=" --paket ch.x.leer --katalog "$katalog"
pruefe "Katalog: App unbekannt"            "linux=nein android=nein windows=nein macos=nein quelle=katalog angeboten=" --paket ch.x.neu --katalog "$katalog"
pruefe "Katalog: ios/web ohne Release-Dateien nicht erzwingen" "ios=ja web=ja" --paket ch.x.nuran --katalog "$katalog"
pruefe "Katalog + Release ohne ios/web"    "ios=nein web=nein android=ja" --paket ch.x.voll --katalog "$katalog" --assets "$tmp/a-nur-apk-deb"
pruefe "Katalog + Release mit ios/web"     "ios=ja web=ja" --paket ch.x.voll --katalog "$katalog" --assets "$tmp/a-voll"
pruefe "Katalog nicht erreichbar (fehlt), Release voll" "linux=ja android=ja windows=ja macos=ja ios=ja web=ja quelle=release angeboten=" --paket ch.x.voll --katalog "$tmp/gibts-nicht" --assets "$tmp/a-voll"
pruefe "Katalog kaputt, Release apk+deb"   "linux=ja android=ja windows=nein macos=nein ios=nein web=nein quelle=release" --paket ch.x.voll --katalog "$tmp/kaputt.json" --assets "$tmp/a-nur-apk-deb"
pruefe "Katalog leer, Release apk+deb"     "windows=nein quelle=release" --paket ch.x.voll --katalog "$tmp/leer.json" --assets "$tmp/a-nur-apk-deb"
pruefe "Katalog und Release unklar: bauen" "linux=unklar android=unklar windows=unklar macos=unklar ios=unklar web=unklar quelle=keine" --paket ch.x.voll --katalog "$tmp/kaputt.json" --assets "$tmp/a-leer"
pruefe "ohne Optionen ausser --paket"      "android=unklar quelle=keine" --paket ch.x.voll
pruefe "Version neuer als angeboten"       "neuer=ja"      --paket ch.x.voll --katalog "$katalog" --version 1.0.6
pruefe "Version neuer als die niedrigste"  "neuer=ja"      --paket ch.x.voll --katalog "$katalog" --version 1.0.5
pruefe "Version gleich"                    "neuer=nein"    --paket ch.x.nuran --katalog "$katalog" --version 1.0.1
pruefe "Version aelter"                    "neuer=nein"    --paket ch.x.voll --katalog "$katalog" --version 1.0.3
pruefe "Version 1.0.10 gegen 1.0.9 (numerisch)" "neuer=ja" --paket ch.x.voll --katalog "$katalog" --version 1.0.10
pruefe "Version, App nicht im Katalog"     "neuer=ja"      --paket ch.x.neu --katalog "$katalog" --version 1.0.0
pruefe "Version, Katalog nicht erreichbar" "neuer=unklar"  --paket ch.x.voll --katalog "$tmp/kaputt.json" --version 1.0.5
pruefe "ohne --version keine Zeile neuer"  "angeboten=1.0.4" --paket ch.x.voll --katalog "$katalog"

echo "---"; echo "$n Pruefungen, $fehler Fehler"
[ "$fehler" = 0 ]

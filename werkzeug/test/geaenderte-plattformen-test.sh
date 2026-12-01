#!/usr/bin/env bash
# Tests fuer werkzeug/geaenderte-plattformen.sh: feste Dateilisten rein, Flags raus.
#   werkzeug/test/geaenderte-plattformen-test.sh
set -uo pipefail
hier=$(cd "$(dirname "$0")" && pwd)
skript="$hier/../geaenderte-plattformen.sh"
fehler=0; n=0

# pruefe NAME "ERWARTET" "DATEIEN (Zeilenumbruch)" [Optionen...]
# ERWARTET: Plattformen mit true, Leerzeichen-getrennt (oder "nichts" / "alle")
pruefe() {
  local name=$1 erwartet=$2 dateien=$3; shift 3
  local aus ist=""
  aus=$(printf '%s' "$dateien" | "$skript" "$@") || { echo "FEHLER  $name: Skript scheitert"; fehler=$((fehler+1)); return; }
  n=$((n+1))
  case "$erwartet" in
    alle) erwartet="linux android windows macos ios web" ;;
    nichts) erwartet="" ;;
  esac
  for p in linux android windows macos ios web; do
    grep -qx "$p=true" <<<"$aus" && ist="$ist $p"
  done
  ist=${ist# }
  # Reihenfolge der Ausgabe: wie oben
  local soll=""
  for p in linux android windows macos ios web; do
    [[ " $erwartet " == *" $p "* ]] && soll="$soll $p"
  done
  soll=${soll# }
  # shellcheck disable=SC2001
  if [ "$ist" = "$soll" ]; then echo "ok      $name"; else echo "FEHLER  $name: erwartet [$soll], ist [$ist]"; echo "$aus" | sed 's/^/          /'; fehler=$((fehler+1)); fi
}
anlass() { # NAME ERWARTET DATEIEN [Optionen]
  local name=$1 erwartet=$2 dateien=$3; shift 3
  local ist; ist=$(printf '%s' "$dateien" | "$skript" "$@" | sed -n 's/^anlass=//p'); n=$((n+1))
  if [ "$ist" = "$erwartet" ]; then echo "ok      $name"; else echo "FEHLER  $name: anlass erwartet $erwartet, ist $ist"; fehler=$((fehler+1)); fi
}

pruefe "lib/ baut alles"                alle  $'lib/main.dart\n'
pruefe "tief in lib/"                   alle  $'lib/src/a/b.dart\nREADME.md\n'
pruefe "assets/"                        alle  $'assets/logo.svg\n'
pruefe "test/"                          alle  $'test/a_test.dart\n'
pruefe "l10n/ (Uebersetzungen)"         alle  $'l10n/app_de.arb\n'
pruefe "pubspec.lock"                   alle  $'pubspec.lock\n'
pruefe "pubspec.yaml (Basis-Ref, Pakete)" alle $'pubspec.yaml\n'
pruefe "analysis_options.yaml"          alle  $'analysis_options.yaml\n'
pruefe "nur android/"                   "android"        $'android/app/build.gradle.kts\n'
pruefe "nur linux/paket"                "linux"          $'linux/paket/bauen.sh\nlinux/paket/paket.conf\n'
pruefe "nur windows/"                   "windows"        $'windows/installer/x.iss\n'
pruefe "nur macos/"                     "macos"          $'macos/Runner/Info.plist\n'
pruefe "nur ios/"                       "ios"            $'ios/Runner/Info.plist\n'
pruefe "nur web/"                       "web"            $'web/index.html\n'
pruefe "android + linux"                "linux android"  $'android/a\nlinux/b\n'
pruefe "android + docs"                 "android"        $'android/a\ndocs/x.md\nREADME.md\n'
pruefe "nur README"                     nichts           $'README.md\n'
pruefe "nur docs/"                      nichts           $'docs/bild.png\ndocs/a/b.md\nCHANGELOG.md\n'
pruefe "nur Workflow apps.yml der App"  nichts           $'.github/workflows/apps.yml\n'
pruefe "Workflow ci.yml der App"        nichts           $'.github/workflows/ci.yml\n.github/dependabot.yml\n'
pruefe "Aufrufer app.yml (Eingaben)"    alle             $'.github/workflows/app.yml\n'
pruefe "runner-wahl.yml"                alle             $'.github/workflows/runner-wahl.yml\n'
pruefe "apps-eintrag.json"              nichts           $'apps-eintrag.json\n'
pruefe "unbekannte Datei: im Zweifel alles" alle         $'werkzeug/irgendwas.sh\n'
pruefe "leere Liste"                    nichts           ''
pruefe "Leerzeilen"                     nichts           $'\n\n'
pruefe "ohne Zeilenumbruch am Ende"     "android"        'android/x'
pruefe "lib/ schlaegt android/"         alle             $'android/x\nlib/y.dart\n'
pruefe "pubspec.yaml nur Version"       nichts           $'pubspec.yaml\n' --pubspec-nur-version
pruefe "pubspec nur Version + android"  "android"        $'pubspec.yaml\nandroid/a\n' --pubspec-nur-version
pruefe "pubspec nur Version + lib"      alle             $'pubspec.yaml\nlib/a.dart\n' --pubspec-nur-version
pruefe "--alle (Notausgang)"            alle             $'README.md\n' --alle
pruefe "--alle ohne Eingabe"            alle             '' --alle
# Ordner: App in einem Unterordner (rosenweg-basis: vorlage)
pruefe "ordner: vorlage/android"        "android"        $'vorlage/android/x\n' --ordner vorlage
pruefe "ordner: vorlage/lib"            alle             $'vorlage/lib/x.dart\n' --ordner vorlage
pruefe "ordner: Basis-lib ohne basis-lokal" nichts       $'lib/x.dart\n' --ordner vorlage
pruefe "ordner: Basis-lib mit basis-lokal" alle          $'lib/x.dart\n' --ordner vorlage --basis-lokal
pruefe "ordner: Basis-android mit basis-lokal" alle      $'android/x\n' --ordner vorlage --basis-lokal
pruefe "ordner: Basis-README mit basis-lokal" nichts     $'README.md\ndocs/x.md\n' --ordner vorlage --basis-lokal
pruefe "ordner: Skript selbst (basis-lokal)" alle        $'werkzeug/geaenderte-plattformen.sh\n' --ordner vorlage --basis-lokal
pruefe "ordner: app.yml im Repo-Wurzel" alle             $'.github/workflows/app.yml\n' --ordner vorlage --basis-lokal
pruefe "ordner mit ./ und /"            "linux"          $'app/linux/x\n' --ordner ./app/
# Waechter-Release (workflow_dispatch + veroeffentlichen, Vergleich gegen das letzte v*): dieselben Regeln
pruefe "Waechter-Release: seit Tag nur android/ + Versionssprung" "android" $'pubspec.yaml\nandroid/app/build.gradle.kts\nREADME.md\n' --pubspec-nur-version
pruefe "Waechter-Release: seit Tag nur Versionssprung"  nichts $'pubspec.yaml\n' --pubspec-nur-version
pruefe "Waechter-Release: seit Tag keine Aenderung"     nichts ''
anlass "anlass alle"          alle         $'lib/a.dart\n'
anlass "anlass plattformen"   plattformen  $'android/a\n'
anlass "anlass nichts"        nichts       $'README.md\n'
# Ausgabe-Format
aus=$(printf 'android/a\n' | "$skript"); n=$((n+1))
if grep -qx 'grund=android/a' <<<"$aus" && [ "$(wc -l <<<"$aus")" = 8 ]; then echo "ok      Ausgabeformat"; else echo "FEHLER  Ausgabeformat"; echo "$aus"; fehler=$((fehler+1)); fi

echo "---"; echo "$n Pruefungen, $fehler Fehler"
[ "$fehler" = 0 ]

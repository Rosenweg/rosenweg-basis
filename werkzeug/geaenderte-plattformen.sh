#!/usr/bin/env bash
# Welche Plattformen muessen gebaut werden? Liest die geaenderten Dateien (eine je
# Zeile, Pfade ab Repo-Wurzel, wie `git diff --name-only`) von der Standardeingabe und
# schreibt Zeilen "name=wert" auf die Standardausgabe:
#   linux=true|false  android=...  windows=...  macos=...  ios=...  web=...
#   anlass=alle|plattformen|nichts     (nichts = nur Doku/Workflows: kein Bau)
#   grund=<kurzer Text, welche Datei den Ausschlag gab>
# Aufgerufen vom Job "version" in .github/workflows/app.yml; getestet in
# werkzeug/test/geaenderte-plattformen-test.sh (ohne CI).
#
# Regeln (Stefan, 01.12.2026):
#   alle Plattformen   lib/, assets/, test/, l10n/, pubspec.yaml, pubspec.lock, l10n.yaml,
#                      analysis_options.yaml, die Workflow-Dateien app.yml / runner-wahl.yml
#                      (die aufgerufene Datei und ihre Eingaben) und jede Datei, die hier
#                      nicht vorkommt (im Zweifel bauen)
#   eine Plattform     android/, linux/ (auch linux/paket), windows/, macos/, ios/, web/
#   nichts             *.md, docs/, LICENSE, uebrige .github/ (Workflows der App), apps-eintrag.json
#   pubspec.yaml       zaehlt nur dann nicht, wenn sich allein die Zeile "version:" geaendert hat
#                      (--pubspec-nur-version; ein Release hebt die Version, das baut nicht alles)
#
# Optionen:
#   --ordner DIR     App-Ordner im Repo (Standard ".", in rosenweg-basis selbst "vorlage")
#   --basis-lokal    die App nutzt die Basis aus demselben Repo (Ordner "vorlage"): Aenderungen
#                    an lib/, assets/, android/, ios/, pubspec.* der Basis betreffen alle
#   --alle           alles bauen, egal was geaendert ist (Notausgang, Tag, workflow_dispatch)
#   --pubspec-nur-version   in pubspec.yaml hat sich nur "version:" geaendert
set -euo pipefail

ordner=.; basis_lokal=false; alle=false; nur_version=false
while [ $# -gt 0 ]; do
  case "$1" in
    --ordner) ordner="${2:?--ordner braucht einen Wert}"; shift 2 ;;
    --basis-lokal) basis_lokal=true; shift ;;
    --alle) alle=true; shift ;;
    --pubspec-nur-version) nur_version=true; shift ;;
    *) echo "unbekannte Option: $1" >&2; exit 2 ;;
  esac
done
ordner=${ordner#./}; ordner=${ordner%/}; [ -n "$ordner" ] || ordner=.

linux=false; android=false; windows=false; macos=false; ios=false; web=false
alle_grund=""; einzeln=0; grund_einzeln=""

setze_alle() { [ -n "$alle_grund" ] || alle_grund="$1"; }
setze() { # Plattform, Datei
  einzeln=1
  [ -n "$grund_einzeln" ] || grund_einzeln="$2"
  case "$1" in
    linux) linux=true ;; android) android=true ;; windows) windows=true ;;
    macos) macos=true ;; ios) ios=true ;; web) web=true ;;
  esac
}

# p = Pfad ab Repo-Wurzel; f = Pfad relativ zur App
beurteile() {
  local p=$1 f
  [ -n "$p" ] || return 0
  # die aufgerufene app.yml und ihre Eingaben (Aufrufer: .github/workflows/app.yml)
  case "$p" in
    .github/workflows/app.yml|.github/workflows/runner-wahl.yml) setze_alle "$p"; return 0 ;;
    werkzeug/geaenderte-plattformen.sh) [ "$basis_lokal" = true ] && setze_alle "$p"; return 0 ;;
    .github/*) return 0 ;;
  esac
  if [ "$ordner" != . ]; then
    case "$p" in
      "$ordner"/*) f=${p#"$ordner"/} ;;
      *)
        # ausserhalb des App-Ordners: nur die lokale Basis zaehlt
        if [ "$basis_lokal" = true ]; then
          case "$p" in
            lib/*|assets/*|android/*|ios/*|pubspec.yaml|pubspec.lock|analysis_options.yaml) setze_alle "$p" ;;
          esac
        fi
        return 0 ;;
    esac
  else
    f=$p
  fi
  case "$f" in
    lib/*|assets/*|test/*|l10n/*|l10n.yaml|pubspec.lock|analysis_options.yaml) setze_alle "$p" ;;
    pubspec.yaml) [ "$nur_version" = true ] || setze_alle "$p" ;;
    android/*) setze android "$p" ;;
    linux/*) setze linux "$p" ;;
    windows/*) setze windows "$p" ;;
    macos/*) setze macos "$p" ;;
    ios/*) setze ios "$p" ;;
    web/*) setze web "$p" ;;
    *.md|docs/*|LICENSE|LICENSE.*|apps-eintrag.json|.gitignore|.gitattributes|.editorconfig) ;;
    *) setze_alle "$p" ;;   # unbekannt: im Zweifel bauen
  esac
  return 0
}

if [ "$alle" = true ]; then
  alle_grund="alle_bauen (Notausgang, Tag oder workflow_dispatch)"
else
  while IFS= read -r zeile || [ -n "$zeile" ]; do beurteile "$zeile"; done
fi

if [ -n "$alle_grund" ]; then
  linux=true; android=true; windows=true; macos=true; ios=true; web=true
  anlass=alle; grund=$alle_grund
elif [ "$einzeln" = 1 ]; then
  anlass=plattformen; grund=$grund_einzeln
else
  anlass=nichts; grund="nur Doku oder Workflows der App"
fi
printf 'linux=%s\nandroid=%s\nwindows=%s\nmacos=%s\nios=%s\nweb=%s\nanlass=%s\ngrund=%s\n' \
  "$linux" "$android" "$windows" "$macos" "$ios" "$web" "$anlass" "$grund"

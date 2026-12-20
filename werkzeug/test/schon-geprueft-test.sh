#!/usr/bin/env bash
# Tests fuer werkzeug/schon-geprueft.sh (ohne Netz: gh durch eine Attrappe ersetzt).
#   werkzeug/test/schon-geprueft-test.sh
set -uo pipefail
hier=$(cd "$(dirname "$0")" && pwd)
skript="$hier/../schon-geprueft.sh"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
fehler=0; n=0

# Attrappe: Antworten aus $tmp/antworten (Zeile "<pfad-praefix>\t<antwort>"), sonst Fehler
cat > "$tmp/gh" <<'EOF'
#!/usr/bin/env bash
[ "$1" = api ] || exit 9
pfad=$2
while IFS=$'\t' read -r p a; do
  if [[ "$pfad" == "$p"* ]]; then [ "$a" = FEHLER ] && exit 1; printf '%b\n' "$a"; exit 0; fi
done < "$ANTWORTEN"
exit 1
EOF
chmod +x "$tmp/gh"
export GH="$tmp/gh" ANTWORTEN="$tmp/antworten"

# pruefe NAME ERWARTETER_EXIT ERWARTETE_AUSGABE ANTWORTEN [Optionen]
pruefe() {
  local name=$1 soll_rc=$2 soll_aus=$3 antworten=$4; shift 4
  printf '%b' "$antworten" > "$tmp/antworten"
  local aus rc
  aus=$(cd "$tmp" && GITHUB_RUN_ID=77 "$skript" --repo R/app "$@" 2>/dev/null); rc=$?
  n=$((n+1))
  if [ "$rc" != "$soll_rc" ] || [ "$aus" != "$soll_aus" ]; then
    echo "FEHLER  $name: Exit $rc (soll $soll_rc), Ausgabe '$aus' (soll '$soll_aus')"; fehler=$((fehler+1))
  else echo "ok      $name"; fi
}

L='repos/R/app/actions/workflows/5/runs'
pruefe "gleicher Baum" 0 "https://x/2" \
  "repos/R/app/actions/runs/77\t5\n$L\taaa https://x/1\\\\nbbb https://x/2\nrepos/R/app/git/commits/aaa\tT1\nrepos/R/app/git/commits/bbb\tT2\n" --baum T2
pruefe "kein gleicher Baum" 1 "" \
  "repos/R/app/actions/runs/77\t5\n$L\taaa https://x/1\nrepos/R/app/git/commits/aaa\tT1\n" --baum T9
pruefe "keine Laeufe" 1 "" \
  "repos/R/app/actions/runs/77\t5\n$L\t\n" --baum T2
pruefe "Commit unlesbar wird uebersprungen" 0 "https://x/2" \
  "repos/R/app/actions/runs/77\t5\n$L\taaa https://x/1\\\\nbbb https://x/2\nrepos/R/app/git/commits/aaa\tFEHLER\nrepos/R/app/git/commits/bbb\tT2\n" --baum T2
pruefe "Laufliste scheitert = bauen" 2 "" \
  "repos/R/app/actions/runs/77\t5\n$L\tFEHLER\n" --baum T2
pruefe "Workflow-ID scheitert = bauen" 2 "" \
  "repos/R/app/actions/runs/77\tFEHLER\n" --baum T2
pruefe "Workflow-ID von aussen" 0 "https://x/1" \
  "$L\taaa https://x/1\nrepos/R/app/git/commits/aaa\tT1\n" --baum T1 --workflow-id 5
pruefe "ohne Baum = Fehler" 2 "" ""

echo "$n Tests, $fehler Fehler"
[ "$fehler" -eq 0 ]

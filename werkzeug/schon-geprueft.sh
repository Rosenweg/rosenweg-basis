#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Wurde genau dieser Stand schon in einem Pull Request erfolgreich gebaut?
#
# Stefan 20.12.2026: kein dritter Bau. Nach dem Merge baut der Push auf main
# (mit Release-Warteschlange nur Pruefung) sonst denselben Code ein zweites Mal,
# bevor der Runner-Waechter das signierte Release baut. Hat ein erfolgreicher
# pull_request-Lauf desselben Workflows einen Kopf-Commit mit genau demselben
# Baum (git tree) wie der Push, ist der Stand geprueft: der Push baut nichts.
# Weicht main ab (z. B. inzwischen anderes gemergt), gibt es keinen Treffer und
# der Push baut wie bisher.
#
#   schon-geprueft.sh --baum <tree-sha> [--repo owner/name] [--workflow-id N] [--anzahl 30]
#
# Ausgabe (stdout), Exit 0: Adresse des passenden Laufs.
# Exit 1: kein passender Lauf. Exit 2: Abfrage scheitert (dann bauen).
# Braucht gh mit GH_TOKEN (actions: read, contents: read). --workflow-id fehlt:
# aus dem laufenden Lauf (GITHUB_RUN_ID) gelesen.
# Fuer Tests: GH ersetzt den Befehl gh.
set -uo pipefail

gh_cmd=${GH:-gh}
repo=${GITHUB_REPOSITORY:-}
baum=""; wf=""; anzahl=30
while [ $# -gt 0 ]; do
  case "$1" in
    --baum) baum=$2; shift 2 ;;
    --repo) repo=$2; shift 2 ;;
    --workflow-id) wf=$2; shift 2 ;;
    --anzahl) anzahl=$2; shift 2 ;;
    *) echo "unbekannt: $1" >&2; exit 2 ;;
  esac
done
if [ -z "$baum" ] || [ -z "$repo" ]; then echo "--baum und --repo (oder GITHUB_REPOSITORY) noetig" >&2; exit 2; fi

if [ -z "$wf" ]; then
  [ -n "${GITHUB_RUN_ID:-}" ] || { echo "weder --workflow-id noch GITHUB_RUN_ID" >&2; exit 2; }
  wf=$("$gh_cmd" api "repos/$repo/actions/runs/$GITHUB_RUN_ID" -q .workflow_id) || exit 2
fi
[[ "$wf" =~ ^[0-9]+$ ]] || { echo "Workflow-ID unlesbar: $wf" >&2; exit 2; }

laeufe=$("$gh_cmd" api "repos/$repo/actions/workflows/$wf/runs?event=pull_request&status=success&per_page=$anzahl" \
  -q '.workflow_runs[] | "\(.head_sha) \(.html_url)"') || exit 2

gesehen=" "
while read -r sha url; do
  [ -n "$sha" ] || continue
  [[ "$gesehen" == *" $sha "* ]] && continue
  gesehen="$gesehen$sha "
  # lokal vorhanden (Checkout mit ganzer Geschichte)? sonst ueber die API
  b=$(git rev-parse -q --verify "$sha^{tree}" 2>/dev/null) \
    || b=$("$gh_cmd" api "repos/$repo/git/commits/$sha" -q .tree.sha 2>/dev/null) \
    || continue
  if [ "$b" = "$baum" ]; then echo "$url"; exit 0; fi
done <<<"$laeufe"
exit 1

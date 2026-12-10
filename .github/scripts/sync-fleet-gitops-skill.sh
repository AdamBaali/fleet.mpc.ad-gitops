#!/usr/bin/env bash
# Keep the fleet-gitops skill identical to the one `fleetctl new` ships in fleetdm/fleet.
#
#   sync-fleet-gitops-skill.sh          copy the upstream skill into this repo
#   sync-fleet-gitops-skill.sh --check  exit 1 and print the drift if the repo copy is behind
#
# Needs gh (signed in, or GH_TOKEN set). The weekly workflow runs --check.
set -euo pipefail

REPO=fleetdm/fleet
REF=${FLEET_SKILL_REF:-main}
SRC=cmd/fleetctl/fleetctl/templates/new
# Upstream keeps the skill in .agents/ so every coding agent reads one copy, and a short
# .claude/ entry point that points Claude Code at it. Mirror both paths as they are.
PATHS=(.agents/skills/fleet-gitops .claude/skills/fleet-gitops)
# The one local change: a shorter description. Claude Code loads every skill description
# into each session, so the upstream one (800 characters) costs tokens on every run.
SHORT_DESCRIPTION='description: Change or review a Fleet GitOps repo: default.yml, fleets/*.yml, and the policies, reports, labels, scripts, software, profiles (.mobileconfig, DDM .json, Windows CSP .xml, Android .json) and settings they reference. Use for any change to managed hosts through YAML, even if the user never says "GitOps". Validates against upstream schemas and runs fleetctl dry runs.'

root=$(git rev-parse --show-toplevel)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

files=$(gh api "repos/$REPO/git/trees/$REF?recursive=1" --jq '.tree[] | select(.type == "blob") | .path' |
  grep -E "^$SRC/(\.agents|\.claude)/skills/fleet-gitops/")
[ -n "$files" ] || { echo "No fleet-gitops skill under $SRC at $REPO@$REF" >&2; exit 2; }

while read -r f; do
  rel=${f#"$SRC"/}
  mkdir -p "$tmp/$(dirname "$rel")"
  gh api "repos/$REPO/contents/$f?ref=$REF" -H 'Accept: application/vnd.github.raw' > "$tmp/$rel"
done <<< "$files"

stub="$tmp/.claude/skills/fleet-gitops/SKILL.md"
python3 - "$stub" "$SHORT_DESCRIPTION" <<'EOF'
import sys
path, line = sys.argv[1], sys.argv[2]
text = open(path).read().split('\n')
text = [line if l.startswith('description:') else l for l in text]
open(path, 'w').write('\n'.join(text))
EOF

if [ "${1:-}" = "--check" ]; then
  drift=0
  for p in "${PATHS[@]}"; do
    diff -ru "$root/$p" "$tmp/$p" > "$tmp/drift.diff" 2>&1 || { drift=1; cat "$tmp/drift.diff"; }
  done
  [ "$drift" = 0 ] && echo "fleet-gitops skill matches $REPO@$REF"
  exit "$drift"
fi

for p in "${PATHS[@]}"; do
  rm -rf "${root:?}/$p"
  mkdir -p "$(dirname "$root/$p")"
  cp -R "$tmp/$p" "$root/$p"
done
echo "fleet-gitops skill synced from $REPO@$REF ($(git -C "$root" status --short -- "${PATHS[@]}" | wc -l | tr -d ' ') files changed)"

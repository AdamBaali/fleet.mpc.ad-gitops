#!/usr/bin/env bash
# Lists every installable title in a fleet with its packages (filename and SHA-256), so a GitOps run
# shows whether renamed versions joined one title or made new ones.
# Usage: titles.sh <fleet id>
# Needs FLEET_URL and FLEET_API_TOKEN from the environment or from FLEET_ENV (default ./private/fleet.env).
set -euo pipefail
fleet_id="${1:?usage: titles.sh <fleet id>}"
env_file="${FLEET_ENV:-$PWD/private/fleet.env}"
[ -f "$env_file" ] && { set -a; . "$env_file"; set +a; }
: "${FLEET_URL:?set FLEET_URL}" "${FLEET_API_TOKEN:?set FLEET_API_TOKEN}"
ids=$(curl -sS --fail-with-body -H "Authorization: Bearer $FLEET_API_TOKEN" \
  "${FLEET_URL%/}/api/v1/fleet/software/titles?fleet_id=$fleet_id&available_for_install=true&per_page=100" |
  python3 -I -c 'import json,sys; print(" ".join(str(t["id"]) for t in json.load(sys.stdin)["software_titles"] or []))')
echo "fleet $fleet_id: $(echo "$ids" | wc -w | tr -d ' ') installable titles"
for id in $ids; do "$(dirname "$0")/title.sh" "$id" "$fleet_id"; done

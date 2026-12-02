#!/usr/bin/env bash
# Prints a software title and every package on it (filename, version, SHA-256), so a test can show
# whether an upload added a package to the title.
# Usage: title.sh <title id> <fleet id>
# Needs FLEET_URL and FLEET_API_TOKEN from the environment or from FLEET_ENV (default ./private/fleet.env).
set -euo pipefail
title_id="${1:?usage: title.sh <title id> <fleet id>}"; fleet_id="${2:?fleet id}"
env_file="${FLEET_ENV:-$PWD/private/fleet.env}"
[ -f "$env_file" ] && { set -a; . "$env_file"; set +a; }
: "${FLEET_URL:?set FLEET_URL}" "${FLEET_API_TOKEN:?set FLEET_API_TOKEN}"
curl -sS --fail-with-body -H "Authorization: Bearer $FLEET_API_TOKEN" \
  "${FLEET_URL%/}/api/v1/fleet/software/titles/$title_id?fleet_id=$fleet_id" |
python3 -I -c '
import json, sys
t = json.load(sys.stdin)["software_title"]
# 4.95 lists every package of a title in "packages"; "software_package" holds only the first.
pkgs = t.get("packages") or ([t["software_package"]] if t.get("software_package") else [])
print("title:    %s (id %s, source %s)" % (t["name"], t["id"], t.get("source")))
print("packages: %d" % len(pkgs))
for p in pkgs:
    print("  %-32s version=%-6s sha256=%s" % (p.get("name"), p.get("version") or "-", p.get("hash_sha256")))
'

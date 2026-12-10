#!/usr/bin/env bash
# Builds a fleetd package that enrolls into one fleet. The enroll secret comes from the Fleet API and never prints.
#
# Usage: build-fleetd.sh --fleet <id> --type pkg|msi|deb|rpm [--arch amd64|arm64] [--out file] [--host-url URL] [-- extra fleetctl package flags]
#   --host-url  the address the host uses to reach Fleet, when it differs from FLEET_URL. A local server
#               (fleet-local.sh) is https://localhost:8412 on the Mac but host.docker.internal in a container.
#   The default --out is ./private/fleetd-<fleet>-<type>[-<arch>].<type>: the package holds the enroll secret, so
#   it stays in a git-ignored folder.
#
# Credentials as in fleet-api.sh. With FLEET_INSECURE=1 (a local server) the package gets --insecure, because
# fleetd would otherwise reject the self-signed certificate.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fleet="" type="" arch="" out="" host_url=""
while [ $# -gt 0 ]; do
  case "$1" in
    --fleet) fleet="$2"; shift 2 ;;
    --type) type="$2"; shift 2 ;;
    --arch) arch="$2"; shift 2 ;;
    --out) out="$2"; shift 2 ;;
    --host-url) host_url="$2"; shift 2 ;;
    --) shift; break ;;
    *) echo "unknown option $1 (see the header of this script)" >&2; exit 2 ;;
  esac
done
[ -n "$fleet" ] && [ -n "$type" ] || { sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 2; }

# Same lookup order as fleet-api.sh, so --fleet-url defaults to the server the secret came from.
env_file="${FLEET_ENV:-$PWD/private/fleet.env}"; [ -f "$env_file" ] && { set -a; . "$env_file"; set +a; }
# Fleet 4.x serves secrets under /teams, Fleet 5 under /fleets (it answers 410 on /teams).
secret=$( { "$here/fleet-api.sh" get "/api/v1/fleet/fleets/$fleet/secrets" 2>/dev/null ||
            "$here/fleet-api.sh" get "/api/v1/fleet/teams/$fleet/secrets"; } |
  python3 -I -c 'import json,sys; s=json.load(sys.stdin).get("secrets") or []; print(s[0]["secret"] if s else "")')
[ -n "$secret" ] || { echo "fleet $fleet has no enroll secret; add one in Fleet or GitOps" >&2; exit 1; }

url="${host_url:-${FLEET_URL:-}}"
[ -n "$url" ] || { echo "set FLEET_URL or --host-url" >&2; exit 2; }
mkdir -p "$PWD/private"
out="${out:-$PWD/private/fleetd-$fleet-$type${arch:+-$arch}.$type}"
flags=(--type "$type" --fleet-url "$url" --enroll-secret "$secret" --fleet-desktop --enable-scripts --disable-open-folder --outfile "$out")
[ -n "$arch" ] && flags+=(--arch "$arch")
[ "${FLEET_INSECURE:-}" = 1 ] && flags+=(--insecure)
# fleetctl echoes its flags on some errors; drop any line that carries the secret.
fleetctl package "${flags[@]}" "$@" 2>&1 | grep -vF "$secret" | tail -5
[ -f "$out" ] && echo "built $out for fleet $fleet ($url)"

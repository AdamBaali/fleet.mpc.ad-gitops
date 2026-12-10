#!/usr/bin/env bash
# A throwaway Fleet Premium server on this Mac, for tests that don't need fleet.mpc.ad (no ABM, VPP, or Android).
# Fleet, MySQL and Redis run in Docker. MDM shows as on with self-made APNs and SCEP certificates, so profiles,
# scripts, software and policies work. Nothing here can talk to Apple, so a real Mac can't MDM-enroll.
#
# Usage: fleet-local.sh up [image tag]     start (default tag: latest; pin the customer's version, e.g. v4.96.0)
#        fleet-local.sh status             version, URL, and how many hosts
#        fleet-local.sh env                prints the lines to source: FLEET_URL, FLEET_API_TOKEN, FLEET_INSECURE
#        fleet-local.sh sim <count> [os templates] [mdm probability]
#                                          simulated hosts with osquery-perf, e.g. sim 200 macos_14.1.2:100,windows_11:100
#        fleet-local.sh sim-stop
#        fleet-local.sh logs               the Fleet server's last 100 log lines
#        fleet-local.sh down               stop, keep data
#        fleet-local.sh reset              stop and delete all data
#
# State lives in ~/.fleet-lab/local (outside the repo): compose file, certificates, admin password, API token.
# fleetctl gets a context named "local":  fleetctl get hosts --context local
# The framework helpers use it with:      eval "$(testing/_framework/local/fleet-local.sh env)"
# Hosts reach the server at https://host.docker.internal:8412 (Docker), https://host.lima.internal:8412 (Lima),
# https://192.168.64.1:8412 (Tart), or https://10.0.2.2:8412 (QEMU user network). Build fleetd with --insecure:
# testing/_framework/bin/build-fleetd.sh does that for a local server.
set -euo pipefail
SELF="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
D="${FLEET_LOCAL_DIR:-$HOME/.fleet-lab/local}"; PORT="${FLEET_LOCAL_PORT:-8412}"
SRC="${FLEET_SRC:-$HOME/Documents/GitHub/fleet}"   # fleetdm/fleet checkout, read-only, for osquery-perf
URL="https://localhost:$PORT"
dc() { docker compose -p fleet-local -f "$D/compose.yml" "$@"; }
ready() { for _ in $(seq 1 ${1:-60}); do curl -skf "$URL/healthz" >/dev/null && return 0; sleep 3; done; return 1; }

write_compose() { # tag
  mkdir -p "$D"; chmod 700 "$D"; cd "$D"
  if [ ! -f server.crt ]; then
    # One certificate for every name a lab host uses to reach this Mac.
    openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout server.key -out server.crt -subj "/CN=fleet-local" \
      -addext "subjectAltName=DNS:localhost,DNS:host.docker.internal,DNS:host.lima.internal,IP:127.0.0.1,IP:192.168.64.1,IP:10.0.2.2" 2>/dev/null
    openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout apns.key -out apns.crt \
      -subj "/UID=com.apple.mgmt.External.fleet-local" 2>/dev/null
    openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout scep.key -out scep.crt -subj "/CN=fleet-local SCEP CA" \
      -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign,digitalSignature" 2>/dev/null
    openssl rand -hex 32 > private.key; openssl rand -hex 16 > scep.challenge
    chmod 600 ./*.key scep.challenge
  fi
  ind() { sed 's/^/        /' "$1"; }
  cat > compose.yml <<Y
# Written by testing/_framework/local/fleet-local.sh. Edit the script, not this file.
services:
  mysql:
    image: mysql:8.0.44
    environment: {MYSQL_ROOT_PASSWORD: toor, MYSQL_DATABASE: fleet}
    command: ["--max_allowed_packet=536870912"]
    # Published on localhost only, for SQL tests against Fleet's schema.
    ports: ["127.0.0.1:3316:3306"]
    volumes: ["mysql:/var/lib/mysql"]
    healthcheck: {test: ["CMD", "mysqladmin", "ping", "-ptoor"], interval: 5s, retries: 40}
  redis:
    image: redis:7.4
  fleet:
    image: fleetdm/fleet:$1
    # Fleet publishes amd64 images only; Docker runs them with Rosetta on Apple silicon.
    platform: linux/amd64
    depends_on: {mysql: {condition: service_healthy}, redis: {condition: service_started}}
    command: sh -c "fleet prepare db --no-prompt && fleet serve --dev_license"
    ports: ["$PORT:8080"]
    volumes: ["./server.crt:/certs/server.crt:ro", "./server.key:/certs/server.key:ro"]
    environment:
      FLEET_MYSQL_ADDRESS: mysql:3306
      FLEET_MYSQL_DATABASE: fleet
      FLEET_MYSQL_USERNAME: root
      FLEET_MYSQL_PASSWORD: toor
      FLEET_REDIS_ADDRESS: redis:6379
      FLEET_SERVER_CERT: /certs/server.crt
      FLEET_SERVER_KEY: /certs/server.key
      FLEET_SERVER_PRIVATE_KEY: "$(cat private.key)"
      # Lab mocks (IdP, NDES, webhooks) run on this Mac, a private address Fleet blocks by default.
      FLEET_SERVER_ALLOW_PRIVATE_NETWORK_INTEGRATIONS: "true"
      FLEET_LOGGING_DEBUG: "true"
      FLEET_MDM_APPLE_SCEP_CHALLENGE: "$(cat scep.challenge)"
      FLEET_MDM_APPLE_APNS_CERT_BYTES: |
$(ind apns.crt)
      FLEET_MDM_APPLE_APNS_KEY_BYTES: |
$(ind apns.key)
      FLEET_MDM_APPLE_SCEP_CERT_BYTES: |
$(ind scep.crt)
      FLEET_MDM_APPLE_SCEP_KEY_BYTES: |
$(ind scep.key)
volumes:
  mysql:
Y
  chmod 600 compose.yml
}

first_setup() {
  local pw; pw="Lab-$(openssl rand -hex 10)!"; umask 077; echo "$pw" > "$D/admin.pw"
  fleetctl config set --context local --address "$URL" --tls-skip-verify >/dev/null
  fleetctl setup --context local --email admin@fleet-local.test --name Admin --password "$pw" --org-name "Fleet local lab" >/dev/null
  # Fleet decides "MDM on" at start-up, and setup rewrites app config, so restart once.
  dc restart fleet >/dev/null; ready
}

token() { awk '/^  local:/{c=1;next} c&&/^  [^ ]/{c=0} c&&/token:/{print $2;exit}' "$HOME/.fleet/config"; }

case "${1:-}" in
  up)
    command -v docker >/dev/null && docker info >/dev/null 2>&1 || { echo "start Docker Desktop first" >&2; exit 1; }
    tag="${2:-$(cat "$D/tag" 2>/dev/null || echo latest)}"
    write_compose "$tag"; echo "$tag" > "$D/tag"
    dc pull -q fleet 2>/dev/null || true
    dc up -d --remove-orphans >/dev/null
    ready 100 || { echo "Fleet did not start; run: $0 logs" >&2; exit 1; }
    [ -f "$D/admin.pw" ] || first_setup
    # A token expires; log in again each time so it is current.
    fleetctl login --context local --email admin@fleet-local.test --password "$(cat "$D/admin.pw")" >/dev/null
    "$SELF" status ;;
  status)
    curl -skf "$URL/healthz" >/dev/null || { echo "not running (fleet-local.sh up)"; exit 0; }
    v=$(curl -sk -H "Authorization: Bearer $(token)" "$URL/api/v1/fleet/version" | python3 -I -c 'import json,sys;print(json.load(sys.stdin).get("version"))')
    n=$(curl -sk -H "Authorization: Bearer $(token)" "$URL/api/v1/fleet/hosts/count" | python3 -I -c 'import json,sys;print(json.load(sys.stdin).get("count"))')
    echo "fleet $v at $URL (image tag $(cat "$D/tag")), $n hosts, fleetctl context: local"
    [ -f "$D/sim.pid" ] && kill -0 "$(cat "$D/sim.pid")" 2>/dev/null && echo "osquery-perf running ($D/sim.log)" || true ;;
  env)
    echo "export FLEET_URL=$URL FLEET_API_TOKEN=$(token) FLEET_INSECURE=1" ;;
  sim)
    n="${2:?usage: fleet-local.sh sim <count> [os templates] [mdm probability]}"
    [ -d "$SRC/cmd/osquery-perf" ] || { echo "set FLEET_SRC to a fleetdm/fleet checkout" >&2; exit 1; }
    # Build once per checkout commit. The binary goes outside the checkout, which stays untouched.
    rev=$(git -C "$SRC" rev-parse --short HEAD); bin="$D/osquery-perf-$rev"
    [ -x "$bin" ] || (cd "$SRC" && go build -o "$bin" ./cmd/osquery-perf)
    secret=$(curl -sk -H "Authorization: Bearer $(token)" "$URL/api/v1/fleet/spec/enroll_secret" |
      python3 -I -c 'import json,sys;s=json.load(sys.stdin)["spec"]["secrets"];print(s[0]["secret"] if s else "")')
    if [ -z "$secret" ]; then
      secret=$(openssl rand -hex 16)
      curl -skf -X POST -H "Authorization: Bearer $(token)" "$URL/api/v1/fleet/spec/enroll_secret" \
        -d "{\"spec\":{\"secrets\":[{\"secret\":\"$secret\"}]}}" >/dev/null
    fi
    "$SELF" sim-stop >/dev/null
    nohup "$bin" -server_url "$URL" -enroll_secret "$secret" -host_count "$n" -os_templates "${3:-macos_14.1.2}" \
      -mdm_prob "${4:-0}" -mdm_scep_challenge "$(cat "$D/scep.challenge")" >"$D/sim.log" 2>&1 &
    echo $! > "$D/sim.pid"; echo "osquery-perf started: $n hosts (${3:-macos_14.1.2}); log $D/sim.log" ;;
  sim-stop)
    [ -f "$D/sim.pid" ] && kill "$(cat "$D/sim.pid")" 2>/dev/null; rm -f "$D/sim.pid"; echo "osquery-perf stopped" ;;
  logs)  dc logs --tail 100 fleet ;;
  down)  "$SELF" sim-stop >/dev/null; dc down ;;
  reset)
    "$SELF" sim-stop >/dev/null; [ -f "$D/compose.yml" ] && dc down -v
    rm -rf "$D"; fleetctl config set --context local --address "$URL" >/dev/null 2>&1 || true; echo "deleted $D" ;;
  *) sed -n '2,24p' "$SELF" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

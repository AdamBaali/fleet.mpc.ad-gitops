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
#        fleet-local.sh mcp                set up Claude Code's fleet-local MCP server (up does this too)
#        fleet-local.sh logs               the Fleet server's last 100 log lines
#        fleet-local.sh down               stop, keep data
#        fleet-local.sh reset              stop and delete all data except the server certificate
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
  # Each file is made once. reset keeps server.crt, so Claude Code's trust in it (NODE_EXTRA_CA_CERTS) survives.
  [ -f server.crt ] || openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout server.key -out server.crt \
    -subj "/CN=fleet-local" 2>/dev/null \
    -addext "subjectAltName=DNS:localhost,DNS:host.docker.internal,DNS:host.lima.internal,IP:127.0.0.1,IP:192.168.64.1,IP:10.0.2.2"
  [ -f apns.crt ] || openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout apns.key -out apns.crt \
    -subj "/UID=com.apple.mgmt.External.fleet-local" 2>/dev/null
  [ -f scep.crt ] || openssl req -x509 -newkey rsa:2048 -nodes -days 825 -keyout scep.key -out scep.crt \
    -subj "/CN=fleet-local SCEP CA" -addext "basicConstraints=critical,CA:TRUE" \
    -addext "keyUsage=critical,keyCertSign,cRLSign,digitalSignature" 2>/dev/null
  [ -f private.key ] || openssl rand -hex 32 > private.key
  [ -f scep.challenge ] || openssl rand -hex 16 > scep.challenge
  chmod 600 ./*.key scep.challenge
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

# Fleet's MCP endpoint accepts API-only users only. Claude Code reads the token from mcp.token at each connect
# (headersHelper), so a new token after a reset needs no change to its config.
mcp_setup() {
  local t="$D/mcp.token" root main out
  if ! { [ -s "$t" ] && curl -skf -o /dev/null -H "Authorization: Bearer $(cat "$t")" "$URL/api/v1/fleet/me"; }; then
    # The old token is gone or the data was reset: replace the user, since Fleet never shows a token twice.
    curl -sk -H "Authorization: Bearer $(token)" "$URL/api/v1/fleet/users" | python3 -I -c '
import json,sys
for u in json.load(sys.stdin).get("users",[]):
    if u.get("api_only") and u.get("name")=="Claude MCP": print(u["id"])' | while read -r id; do
      curl -skf -X DELETE -H "Authorization: Bearer $(token)" "$URL/api/v1/fleet/users/$id" >/dev/null; done
    out=$(fleetctl user create --context local --api-only --name "Claude MCP" --global-role admin 2>&1)
    (umask 077; printf '%s' "$out" | grep -oE '[A-Za-z0-9+/=_-]{40,}' | tail -1 > "$t")
    [ -s "$t" ] || { echo "could not create the MCP user" >&2; return 1; }
  fi
  command -v claude >/dev/null || return 0
  root=$(git -C "$(dirname "$SELF")" rev-parse --show-toplevel)
  # Registered per checkout (local scope), so other repos never see this server.
  (cd "$root" && claude mcp get fleet-local >/dev/null 2>&1 || claude mcp add-json --scope local fleet-local \
    "{\"type\":\"http\",\"url\":\"$URL/api/v1/fleet/mcp\",\"headersHelper\":\"printf '{\\\"Authorization\\\":\\\"Bearer %s\\\"}' \\\"\$(cat $t)\\\"\"}" >/dev/null)
  main=$(dirname "$(git -C "$root" rev-parse --path-format=absolute --git-common-dir)")
  # A worktree made with plain git worktree add misses .worktreeinclude, and ~/.claude.json keys the servers
  # switched off per checkout by path. Copy both from the main checkout so every worktree loads the same tools.
  if [ "$root" != "$main" ]; then
    [ -f "$root/.claude/settings.local.json" ] || { [ -f "$main/.claude/settings.local.json" ] &&
      mkdir -p "$root/.claude" && cp "$main/.claude/settings.local.json" "$root/.claude/"; }
    python3 -I - "$HOME/.claude.json" "$main" "$root" <<'P'
import json,os,sys
p,main,root=sys.argv[1:]; d=json.load(open(p)); pr=d.get("projects",{})
off=pr.get(main,{}).get("disabledMcpServers",[]); cur=pr.setdefault(root,{}).get("disabledMcpServers",[])
if off and not set(off)<=set(cur):
    pr[root]["disabledMcpServers"]=sorted(set(cur)|set(off))
    open(p+".tmp","w").write(json.dumps(d,indent=2)); os.replace(p+".tmp",p)
    print("Switched off the same MCP servers here as in the main checkout.")
P
  fi
  # The server certificate is self-signed. Trust that one file for this checkout, not all TLS.
  python3 -I - "$root/.claude/settings.local.json" "$D/server.crt" <<'P'
import json,os,sys
p,crt=sys.argv[1:]; d=json.load(open(p)) if os.path.exists(p) else {}
if d.get("env",{}).get("NODE_EXTRA_CA_CERTS")!=crt:
    d.setdefault("env",{})["NODE_EXTRA_CA_CERTS"]=crt
    os.makedirs(os.path.dirname(p),exist_ok=True); open(p,"w").write(json.dumps(d,indent=2)+"\n")
    print("Claude Code now trusts the local Fleet certificate here. New sessions pick it up.")
P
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
    mcp_setup
    "$SELF" status ;;
  mcp)
    curl -skf "$URL/healthz" >/dev/null || { echo "not running (fleet-local.sh up)"; exit 1; }
    mcp_setup && echo "fleet-local MCP ready: $URL/api/v1/fleet/mcp" ;;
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
    # Keep the server certificate: Claude Code trusts this exact file, and loads it only when a session starts.
    find "$D" -mindepth 1 ! -name server.crt ! -name server.key -exec rm -rf {} + 2>/dev/null || true
    fleetctl config set --context local --address "$URL" >/dev/null 2>&1 || true; echo "deleted the data in $D" ;;
  *) sed -n '2,25p' "$SELF" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

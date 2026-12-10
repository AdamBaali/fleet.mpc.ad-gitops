#!/usr/bin/env bash
# Fleet API helper for test runs. Read commands print only the fields a test records, so saved output holds no IP
# addresses, users, or software lists that a public repo doesn't need.
#
# Usage: fleet-api.sh version
#        fleet-api.sh host <serial|uuid|hostname|id>    one host: OS, fleetd versions, fleet, MDM status, last seen
#        fleet-api.sh hosts <fleet id>                  one line per host in a fleet
#        fleet-api.sh wait-host <identifier> [seconds]  polls every 5 s until the host exists (default 900 s)
#        fleet-api.sh watch <identifier> [seconds] [interval]
#                                                       one line each time the host's fleet, MDM, labels or profiles change
#        fleet-api.sh activity <host id>                the host's activities, newest first
#        fleet-api.sh run-script <host id> <script name> <fleet id> [wait seconds]
#                                                       runs a saved script and prints its exit code and output
#        fleet-api.sh get <path>                        raw JSON, for anything the commands above don't cover
#        fleet-api.sh send <METHOD> <path> ['<json>']     POST, PATCH or DELETE with a nested JSON body
#
# Credentials, first match wins:
#   1. the KEY=VALUE file in FLEET_ENV (default ./private/fleet.env, the project's git-ignored file)
#   2. FLEET_URL and FLEET_API_TOKEN in the environment
#   3. the fleetctl context in FLEET_CONTEXT (for example "local" for testing/_framework/local/fleet-local.sh)
# The token reaches curl on stdin, so it never shows in argv, ps output, or ev_cmd logs.
set -euo pipefail
env_file="${FLEET_ENV:-$PWD/private/fleet.env}"
[ -f "$env_file" ] && { set -a; . "$env_file"; set +a; }
if [ -z "${FLEET_URL:-}" ] || [ -z "${FLEET_API_TOKEN:-}" ]; then
  if [ -n "${FLEET_CONTEXT:-}" ] && [ -f "$HOME/.fleet/config" ]; then
    eval "$(python3 -I - "$FLEET_CONTEXT" <<'PY'
import os, re, shlex, sys
txt = open(os.path.expanduser("~/.fleet/config")).read()
m = re.search(r"^  %s:\n((?:    .*\n?)+)" % re.escape(sys.argv[1]), txt, re.M)
if m:
    for k, v in re.findall(r"^    (address|token):\s*(\S+)", m.group(1), re.M):
        print("%s=%s" % ({"address": "FLEET_URL", "token": "FLEET_API_TOKEN"}[k], shlex.quote(v)))
PY
)"
  fi
fi
: "${FLEET_URL:?set FLEET_URL (private/fleet.env), or FLEET_CONTEXT to a fleetctl context}"
: "${FLEET_API_TOKEN:?set FLEET_API_TOKEN (private/fleet.env), or FLEET_CONTEXT to a fleetctl context}"
# A local server uses a self-signed certificate. FLEET_INSECURE=1 accepts it; fleet-local.sh env sets it.
k=(); [ "${FLEET_INSECURE:-}" = 1 ] && k=(-k)

api() { # METHOD path [body]
  local b=() out rc=0; [ -n "${3:-}" ] && b=(--data-binary "$3")
  out=$(printf 'header = "Authorization: Bearer %s"\n' "$FLEET_API_TOKEN" |
    curl -sS --fail-with-body ${k[@]+"${k[@]}"} -K - -X "$1" -H 'Content-Type: application/json' \
      ${b[@]+"${b[@]}"} "${FLEET_URL%/}$2" 2>&1) || rc=$?
  # On failure Fleet's message goes to stderr, so a pipe into a JSON parser can't swallow the reason.
  if [ "$rc" = 0 ]; then printf '%s\n' "$out"; else printf '%s %s: %s\n' "$1" "$2" "$out" >&2; return "$rc"; fi
}
get() { api GET "$1"; }
# Fleet 5 renamed the team_id query parameter to fleet_id and answers 422 to the old name. Fleet 4 ignores
# fleet_id on some endpoints and returns every fleet's rows, so pick the name from the server's version.
fp() {
  [ -n "${_fp:-}" ] || { local v; v=$(get /api/v1/fleet/version | python3 -I -c 'import json,sys;print(json.load(sys.stdin)["version"])')
    case "$v" in [0-4].*) _fp=team_id ;; *) _fp=fleet_id ;; esac; }
  echo "$_fp"
}
enc() { python3 -I -c 'import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1], safe=""))' "$1"; }
host_json() {
  case "$1" in
    *[!0-9]*)
      # Fleet 4 looks up a serial, UUID or hostname at /hosts/identifier/. Fleet 5 removed that path (410 Gone)
      # and /hosts/<x> takes the same identifiers, so one helper works on both versions.
      local out
      if out=$(get "/api/v1/fleet/hosts/identifier/$(enc "$1")?exclude_software=true" 2>&1); then printf '%s' "$out"
      else case "$out" in *"410"*|*'"Gone"'*) get "/api/v1/fleet/hosts/$(enc "$1")?exclude_software=true" ;;
                         *) printf '%s\n' "$out" >&2; return 1 ;; esac
      fi ;;
    *) get "/api/v1/fleet/hosts/$1?exclude_software=true" ;;
  esac
}

show_host() {
  python3 -I -c '
import json, sys
h = json.load(sys.stdin)["host"]
mdm = h.get("mdm") or {}
for k, v in (
    ("id", h.get("id")), ("hostname", h.get("hostname")), ("platform", h.get("platform")),
    ("os_version", h.get("os_version")), ("orbit_version", h.get("orbit_version")),
    ("osquery_version", h.get("osquery_version")),
    ("fleet", h.get("fleet_name") or h.get("team_name") or "Unassigned"),
    ("mdm_enrollment", mdm.get("enrollment_status")), ("status", h.get("status")),
    ("last_seen", h.get("seen_time")), ("disk_encryption", h.get("disk_encryption_enabled"))):
    print("%-16s %s" % (k, v))
'
}

# One line of state for watch. Each part is something a test timeline compares against what the host shows.
state_line() {
  python3 -I -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    print("no JSON from Fleet"); sys.exit()
h = d.get("host")
if not h:
    msg = d.get("message", "")
    print("host not in Fleet yet" if "not found" in msg.lower() else "Fleet error: " + msg); sys.exit()
mdm = h.get("mdm") or {}
labels = sorted(l["name"] for l in h.get("labels") or [] if l.get("label_type") != "builtin")
profs = sorted("%s=%s%s" % (p.get("name"), p.get("status"), (" (" + p["detail"] + ")") if p.get("detail") else "")
               for p in mdm.get("profiles") or [])
print("id=%s status=%s fleet=\"%s\" mdm=%s labels=%s profiles=[%s]" % (
    h.get("id"), h.get("status"), h.get("fleet_name") or h.get("team_name") or "Unassigned",
    mdm.get("enrollment_status"), ",".join(labels) or "-", "; ".join(profs) or "-"))
'
}

case "${1:?see the header of this script}" in
  version) get /api/v1/fleet/version | python3 -I -c 'import json,sys; print(json.load(sys.stdin)["version"])' ;;
  host)    host_json "${2:?usage: fleet-api.sh host <identifier>}" | show_host ;;
  hosts)
    get "/api/v1/fleet/hosts?$(fp)=${2:?usage: fleet-api.sh hosts <fleet id>}&per_page=500" | python3 -I -c '
import json, sys
for h in json.load(sys.stdin).get("hosts") or []:
    print("%-6s %-32s %-10s %-8s %s" % (h["id"], (h.get("hostname") or "")[:32], h.get("platform"), h.get("status"), h.get("orbit_version") or "-"))' ;;
  wait-host)
    id="${2:?usage: fleet-api.sh wait-host <identifier> [seconds]}"; end=$(( $(date +%s) + ${3:-900} ))
    while [ "$(date +%s)" -lt "$end" ]; do
      # 404 means not enrolled yet. Any other failure is a setup problem, so stop and show it.
      if out=$(host_json "$id" 2>&1); then printf '%s' "$out" | show_host; exit 0; fi
      case "$out" in *"not found"*|*"404"*) sleep 5 ;; *) echo "$out" >&2; exit 1 ;; esac
    done
    echo "host $id did not appear" >&2; exit 1 ;;
  watch)
    # Start it before the step under test. Times are UTC; +mm:ss is time since the watch started.
    id="${2:?usage: fleet-api.sh watch <identifier> [seconds] [interval]}"; limit="${3:-1800}"; every="${4:-5}"
    start=$(date +%s); last=""
    while [ $(( $(date +%s) - start )) -lt "$limit" ]; do
      s=$(host_json "$id" 2>/dev/null | state_line || true)
      if [ "$s" != "$last" ]; then
        e=$(( $(date +%s) - start )); printf '%s +%02d:%02d %s\n' "$(date -u +%FT%TZ)" $((e / 60)) $((e % 60)) "$s"; last="$s"
      fi
      sleep "$every"
    done ;;
  activity)
    get "/api/v1/fleet/hosts/${2:?usage: fleet-api.sh activity <host id>}/activities?per_page=100" | python3 -I -c '
import json, sys
for a in (json.load(sys.stdin).get("activities") or []):
    print(a.get("created_at"), a.get("type"), json.dumps(a.get("details") or {}, sort_keys=True))' ;;
  run-script)
    u="usage: fleet-api.sh run-script <host id> <script name> <fleet id> [wait seconds]"
    host="${2:?$u}"; name="${3:?$u}"; fleet="${4:?$u}"; wait_s="${5:-600}"
    sid=$(get "/api/v1/fleet/scripts?$(fp)=$fleet&per_page=500" | python3 -I -c '
import json, sys; n = sys.argv[1]
print(next((s["id"] for s in json.load(sys.stdin).get("scripts") or [] if s["name"] == n), ""))' "$name")
    [ -n "$sid" ] || { echo "no script named $name in fleet $fleet (has GitOps applied?)" >&2; exit 1; }
    eid=$(api POST /api/v1/fleet/scripts/run "{\"host_id\": $host, \"script_id\": $sid}" |
      python3 -I -c 'import json,sys; print(json.load(sys.stdin)["execution_id"])')
    echo "script_id=$sid execution_id=$eid queued $(date -u +%FT%TZ)"
    end=$(( $(date +%s) + wait_s ))
    while [ "$(date +%s)" -lt "$end" ]; do
      res=$(get "/api/v1/fleet/scripts/results/$eid")
      # exit_code stays null until the host reports. Fleet keeps only the end of a long output.
      if printf '%s' "$res" | python3 -I -c 'import json,sys; sys.exit(0 if json.load(sys.stdin).get("exit_code") is not None else 1)'; then
        printf '%s' "$res" | python3 -I -c '
import json, sys
r = json.load(sys.stdin)
print("exit_code=%s runtime=%ss host_timeout=%s" % (r.get("exit_code"), r.get("runtime"), r.get("host_timeout")))
print(r.get("output") or "")'
        exit 0
      fi
      sleep 10
    done
    echo "no result after ${wait_s}s; check the host's activity in Fleet" >&2; exit 1 ;;
  get)  get "${2:?usage: fleet-api.sh get <path>}" ;;
  send) api "${2:?usage: fleet-api.sh send <METHOD> <path> [json]}" "${3:?path}" "${4:-}" ;;
  *) echo "unknown command: $1" >&2; exit 2 ;;
esac

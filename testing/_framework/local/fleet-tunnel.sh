#!/usr/bin/env bash
# Give the local Fleet a public HTTPS name through a Cloudflare Tunnel, for tests that need one: phones, IdP callbacks,
# webhooks from the internet, or hosts off this Mac. Cloudflare holds a real certificate, so fleetd needs no --insecure.
# Anyone who finds the URL reaches the Fleet login page: stop the tunnel when the test ends.
#
# Usage: fleet-tunnel.sh quick                 a random https://<words>.trycloudflare.com name, no Cloudflare account
#        fleet-tunnel.sh named <hostname>      your own name (for example dev.example.com); needs a one-time
#                                              `cloudflared tunnel login` by you in the browser, for a zone you own
#        fleet-tunnel.sh url | stop | status
# Then point Fleet at the name, so packages and MDM use it:
#        fleet-api.sh send PATCH /api/v1/fleet/config '{"server_settings":{"server_url":"https://<name>"}}'
set -euo pipefail
command -v cloudflared >/dev/null || { echo "cloudflared is not installed: brew install cloudflared" >&2; exit 1; }
D="${FLEET_LAB_DIR:-$HOME/.fleet-lab}/local"; mkdir -p "$D"
ORIGIN="${FLEET_ORIGIN:-https://localhost:8412}"
TUN=fleet-lab

start() { # args for cloudflared after the origin flags
  [ -f "$D/tunnel.pid" ] && kill -0 "$(cat "$D/tunnel.pid")" 2>/dev/null && { echo "tunnel already running: $0 url" >&2; exit 1; }
  # --no-tls-verify because the origin is the local Fleet's self-signed certificate; Cloudflare's edge serves a real one.
  nohup cloudflared tunnel --no-autoupdate --no-tls-verify "$@" >"$D/tunnel.log" 2>&1 &
  echo $! >"$D/tunnel.pid"
}

case "${1:-}" in
  quick)
    rm -f "$D/tunnel.url"; start --url "$ORIGIN"
    for _ in $(seq 1 30); do u=$(grep -oE 'https://[a-z0-9-]+\.trycloudflare\.com' "$D/tunnel.log" | head -1) && [ -n "$u" ] && break; sleep 1; done
    [ -n "${u:-}" ] || { echo "no URL after 30 s; see $D/tunnel.log" >&2; exit 1; }
    # Hand out the name only once it resolves: macOS caches a "no such host" answer, so asking too early breaks it for minutes.
    for _ in $(seq 1 60); do grep -q 'Registered tunnel connection' "$D/tunnel.log" && [ -n "$(dig +short "${u#https://}" @1.1.1.1)" ] && break; sleep 1; done
    sleep 5
    echo "$u" | tee "$D/tunnel.url" ;;
  named)
    host="${2:?usage: fleet-tunnel.sh named <hostname>}"
    [ -f "$HOME/.cloudflared/cert.pem" ] || { echo "run 'cloudflared tunnel login' first (opens the browser; you pick the zone)" >&2; exit 1; }
    cloudflared tunnel info "$TUN" >/dev/null 2>&1 || cloudflared tunnel create "$TUN" >/dev/null
    # No --overwrite-dns: a typo such as fleet.mpc.ad would repoint a live server. An existing record makes this fail instead.
    out=$(cloudflared tunnel route dns "$TUN" "$host" 2>&1) || { echo "$out" | grep -q 'already exists' || { echo "$out" >&2; exit 1; }; }
    # cloudflared adds the login's zone to a name outside it, so say which record it made.
    echo "$out" | grep -oE 'CNAME [^ ]+' >&2 || true
    start run --url "$ORIGIN" "$TUN"
    for _ in $(seq 1 30); do grep -q 'Registered tunnel connection' "$D/tunnel.log" && break; sleep 1; done
    echo "https://$host" | tee "$D/tunnel.url" ;;
  url)    cat "$D/tunnel.url" ;;
  status) if [ -f "$D/tunnel.pid" ] && kill -0 "$(cat "$D/tunnel.pid")" 2>/dev/null; then echo "running: $(cat "$D/tunnel.url" 2>/dev/null)"; else echo "stopped"; fi ;;
  stop)   [ -f "$D/tunnel.pid" ] && kill "$(cat "$D/tunnel.pid")" 2>/dev/null || true; rm -f "$D/tunnel.pid" "$D/tunnel.url"; echo stopped ;;
  *) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

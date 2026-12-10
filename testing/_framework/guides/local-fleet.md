# Local Fleet server

A Fleet Premium server in Docker on this Mac. Use it for tests that don't need the lab Fleet at fleet.mpc.ad:
a customer's exact Fleet version, an upgrade rehearsal, API or GitOps behaviour, scripts, software, policies, reports,
or load. It costs no cloud time, and `reset` gives a clean server in about a minute.

Use fleet.mpc.ad instead when the test needs Apple Business Manager, VPP, Android Enterprise, a real APNs certificate,
a public URL (phones, IdP callbacks from the internet), or the lab's existing hosts and history.


## Start and stop

```bash
testing/_framework/local/fleet-local.sh up             # latest image; first run creates certificates and an admin
testing/_framework/local/fleet-local.sh up v4.96.0     # a customer's version (the tag sticks until you pass another)
testing/_framework/local/fleet-local.sh status
testing/_framework/local/fleet-local.sh down           # stop, keep data
testing/_framework/local/fleet-local.sh reset          # stop and delete everything but the server certificate
```

State lives in `~/.fleet-lab/local`, outside the repo: certificates, the compose file, the admin password (`admin.pw`,
mode 600). The UI is https://localhost:8412 (self-signed certificate) and the admin is `admin@fleet-local.test`.

Moving to an older tag on the same data fails: Fleet won't run on a database a newer version migrated. Run `reset` first.


## Use it from the framework

```bash
eval "$(testing/_framework/local/fleet-local.sh env)"   # FLEET_URL, FLEET_API_TOKEN, FLEET_INSECURE=1
export FLEET_ENV=/dev/null                               # skip the project's private/fleet.env
testing/_framework/bin/fleet-api.sh version
fleetctl get hosts --context local
fleetctl gitops --context local -f <repo>/default.yml --dry-run
```

`fleet-api.sh` also reads a fleetctl context directly: `FLEET_CONTEXT=local FLEET_INSECURE=1`.

### Claude Code's Fleet MCP

`up` sets up a `fleet-local` MCP server for the checkout it runs from, so Claude can query the local Fleet:

- Fleet's MCP endpoint takes API-only users only. `up` creates one, named "Claude MCP", and keeps its token in
  `~/.fleet-lab/local/mcp.token`. After a `reset`, the next `up` makes a new user and token.
- Claude Code reads the token from that file at each connect, so a new token needs no config change.
- The server certificate is self-signed. `up` adds `NODE_EXTRA_CA_CERTS` to the checkout's
  `.claude/settings.local.json`, which git ignores. `reset` keeps the certificate, so that trust lasts.
- A session started before the first `up` loads the certificate at its next start. Run `/mcp` to reconnect after a reset.
- New worktrees get the main checkout's `.claude/settings.local.json` through `.worktreeinclude`. `up` copies it when a
  worktree was made with plain `git worktree add`, and also copies the MCP servers switched off in the main checkout.


## Hosts

| Host | Reach the server at | Build fleetd with |
|---|---|---|
| Docker container (`hosts/linux-docker.sh`) | `https://host.docker.internal:8412` | `build-fleetd.sh --fleet <id> --type deb --arch arm64 --host-url https://host.docker.internal:8412` |
| Lima VM (`vm/lima.sh`) | `https://host.lima.internal:8412` | the same, with that URL |
| Tart macOS VM (`vm/tart.sh`) | `https://192.168.64.1:8412` | `--type pkg --host-url https://192.168.64.1:8412` |
| QEMU Windows VM (`vm/qemu-boot.sh`) | `https://10.0.2.2:8412` | `--type msi --arch arm64 --host-url https://10.0.2.2:8412` |
| Simulated hosts | built in | `fleet-local.sh sim <count> <templates>` |

The server certificate covers all of those names. `build-fleetd.sh` adds `--insecure` when `FLEET_INSECURE=1`, because
fleetd doesn't trust the self-signed certificate. Packages hold the enroll secret, so they go to `private/`.


## Simulated hosts

`fleet-local.sh sim 200 macos_14.1.2:100,windows_11:80,ubuntu_22.04:20` builds `cmd/osquery-perf` from the fleetdm/fleet
checkout in `FLEET_SRC` (default `~/Documents/GitHub/fleet`, read-only; the binary goes to `~/.fleet-lab/local`) and
starts it in the background. Templates: `macos_13.6.2`, `macos_14.1.2`, `windows_11`, `windows_11_22H2_2861`,
`ubuntu_22.04`, `rhel_8`, `rhel_9`, `rhel_10`, `iphone_14.6`, `iphone_17`, `ipad_13.18`, `android`.
The fourth argument is the share of hosts that MDM-enroll (0 to 1).

Simulated hosts answer queries with canned data. Use them for load, UI paging, policy counts and API pagination, not as
evidence of what a real host reports. `sim-stop` ends them; their host records stay until `reset`.


## What works and what doesn't

| Works | Doesn't |
|---|---|
| Premium features (`--dev_license`): fleets, policies, scripts, software, reports, labels | Real Apple MDM: the APNs certificate is self-made, so Apple never delivers a push |
| MDM shows as on, so profile and MDM UI and API paths run | ABM, ADE, VPP, Android Enterprise |
| GitOps dry runs and applies with `--context local` | Anything reached from outside this Mac, unless a tunnel is up (below) |
| Webhooks and mock IdPs on this Mac (private network integrations are allowed) | Email (no SMTP) |
| MySQL on `127.0.0.1:3316` (root / toor) for SQL checks | |


## A public name with a Cloudflare Tunnel

Some tests need Fleet on a public HTTPS name: a phone on mobile data, an IdP callback, a webhook from a cloud service, or a host off this Mac.
`local/fleet-tunnel.sh` publishes the local Fleet through a Cloudflare Tunnel. Cloudflare serves a real certificate, so fleetd needs no `--insecure`.

```bash
brew install cloudflared                          # once
local/fleet-tunnel.sh quick                       # https://<words>.trycloudflare.com, no account
local/fleet-tunnel.sh named dev.<your-zone>       # your own name; run `cloudflared tunnel login` yourself first
bin/fleet-api.sh send PATCH /api/v1/fleet/config '{"server_settings":{"server_url":"https://<name>"}}'
local/fleet-tunnel.sh stop
```

- `quick` waits until the name resolves before printing it. macOS caches a "no such host" answer, so an early request breaks the name for minutes.
- Build packages for hosts off this Mac with `--host-url https://<name>`. Lab VMs can keep the local address.
- Anyone who finds the URL reaches the Fleet login page. Stop the tunnel when the test ends.
- `named` creates the tunnel `fleet-lab` and a CNAME once, and reuses both after that. It refuses to replace a DNS record that points elsewhere, so a typo cannot repoint a live server.
- The admin password is random and lives in `~/.fleet-lab/local/admin.pw`. MySQL listens on localhost only, so the tunnel exposes the Fleet login page and nothing else.
- Do sign-ins and API work through `https://localhost:8412`. It is the same server, and Claude enters test credentials only on local or test-labelled names. For a named tunnel, pick a name with a test label such as `dev` or `staging`.
- The Cloudflare account login is yours. `cloudflared tunnel login` opens the browser once and leaves `~/.cloudflared/cert.pem`, which the script uses after that.

## Fleet 5 API changes the helpers handle

Checked against the 5.0.0 image on 2026-12-10.
- `GET /hosts/identifier/<x>` returns 410. `GET /hosts/<x>` takes a serial, UUID or hostname instead.
- `team_id` query parameters return 422. Use `fleet_id`.
- `/teams/<id>/secrets` returns 410. Use `/fleets/<id>/secrets`.

`fleet-api.sh` and `build-fleetd.sh` pick the right form from the server's version, so the same commands work on
Fleet 4 customer servers.

---
name: fleet-test-local-server
description: Run a throwaway Fleet Premium server on this Mac in Docker at an exact version, with simulated hosts and Docker, Lima, Tart or QEMU hosts enrolled. Use for version-specific tests, upgrade rehearsals, API or GitOps behaviour, or anything that would touch the shared lab Fleet. Not for ABM, VPP, Android Enterprise or real Apple MDM.
allowed-tools: Read, Grep, Glob, Edit, Write, Bash
---

# Local Fleet server

Task: $ARGUMENTS

Read `testing/_framework/guides/local-fleet.md` and `guides/lab-capacity.md`. Then:

1. Decide the server. Use the local one unless the test needs ABM, VPP, Android Enterprise, real Apple MDM, or the lab's
   existing hosts. For a public HTTPS name, run `local/fleet-tunnel.sh` (see the guide). Say which server and why in
   `TEST_PLAN.md`.
2. `testing/_framework/local/fleet-local.sh up <tag>` with the customer's Fleet version (for example `v4.96.0`). Record
   `fleet-local.sh status` as the first evidence item. `up` also sets up the `fleet-local` MCP server. Run `bin/status.sh` first: another session may already use it;
   then make your own fleet instead of resetting.
3. `eval "$(testing/_framework/local/fleet-local.sh env)"; export FLEET_ENV=/dev/null` before `bin/fleet-api.sh` and
   `bin/build-fleetd.sh`. Use `fleetctl ... --context local` for fleetctl.
4. Hosts, cheapest first: simulated hosts (`fleet-local.sh sim`) for counts, paging and load; Docker containers
   (`hosts/linux-docker.sh`) for real osquery on Linux; Lima, Tart or QEMU VMs only when the test needs a kernel, systemd,
   macOS or Windows. Build fleetd with `--host-url` set to the address in the guide's table.
5. Save evidence with `ev_cmd` as usual. Simulated hosts return canned data: never cite them as what a real host reports.
6. At the end, `sim-stop`, remove containers and VMs, and run `down` (or `reset` if the plan says the data isn't needed).
   List anything left running in `HANDOFF.md`.

Lima and Tart are optional installs. If one is missing, tell the user the `brew install` line from the guide instead of
installing it.

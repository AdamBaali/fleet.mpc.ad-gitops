# Handoff: linux-pov-asks

## State
Plan written (BRIEF.md, TEST_PLAN.md). No test has run. The cloud session that wrote the plan can't reach Docker Hub
or updates.fleetdm.com, so every test runs on the Mac.

## Next steps
Run from the repo root on the Mac, in Claude Code, with the `test-issue` skill (Phase 2).

1. Local Fleet at the customer's version:
   ```
   testing/_framework/local/fleet-local.sh up v5.0.0
   eval "$(testing/_framework/local/fleet-local.sh env)"
   ```
2. Three fleets `linux-a`, `linux-b`, `linux-c` (no enroll secret on `linux-c`), through `fleetctl gitops --context local`.
3. Packages for containers and VMs:
   ```
   testing/_framework/bin/build-fleetd.sh --fleet <linux-a id> --type deb --host-url https://host.docker.internal:8412
   testing/_framework/bin/build-fleetd.sh --fleet <linux-a id> --type deb --host-url https://host.docker.internal:8412 --out private/fleetd-noupdates.deb -- --disable-updates
   ```
4. Agent-now tests in parallel (at most 3 agents): T-2, T-3, T-4, T-10, T-11, T-15.
5. Mac tests: T-6, T-7, T-8 (Docker plus network to updates.fleetdm.com), T-9, T-14, T-16 (Lima).
6. Overnight queue: T-5, T-13.
7. Yours: T-12 (VM with swtpm), T-1 and T-17 (UI walk, or an agent with Chrome).
8. Each test: `export EV=testing/linux-pov-asks/test-evidence/<T-n>; . testing/_framework/bin/ev.sh`, one `## Result:` line in RESULTS.md.

## Running services (keep them on)
None yet.

## Teardown
- `testing/_framework/local/fleet-local.sh down` (or `reset`)
- `testing/_framework/hosts/linux-docker.sh ls`, then `rm` each lab container
- `testing/_framework/vm/lima.sh ls`, then `rm` each lab VM
- Stand-in CA and stand-in SentinelOne containers from T-10 and T-11
- Fleet secret variables `FLEET_SECRET_S1_TOKEN` and `FLEET_SECRET_CA_TOKEN` on the local server

## Rules learned
- Tests use local Fleet only. Nothing here changes fleet.mpc.ad.

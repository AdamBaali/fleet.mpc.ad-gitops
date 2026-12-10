---
name: fleet-test-linux-host
description: Get a Linux test host for a Fleet test (Docker container or Lima VM), install fleetd, run commands, and record ground truth. Use when a Fleet test needs a Linux host.
allowed-tools: Read, Grep, Glob, Edit, Write, Bash
---

# Linux test host

Task: $ARGUMENTS

Read `testing/_framework/guides/linux-hosts.md`. Use a Docker container (`hosts/linux-docker.sh`) unless the test needs
systemd, a reboot, disk encryption, or a desktop. For those, use a Lima VM (`vm/lima.sh`); if Lima is missing, tell the
user to run `brew install lima` instead of installing it.

Build fleetd with `bin/build-fleetd.sh` for the fleet under test and keep the package in `private/`. Against the local
Fleet (`local/fleet-local.sh`), pass `--host-url https://host.docker.internal:8412` for Docker or
`https://host.lima.internal:8412` for Lima. Wait for the host with `bin/fleet-api.sh wait-host <name>`.

First evidence item: the script's `facts` command. Record what the host did with `gt-lib.sh` and compare it with Fleet.
Remove containers and VMs at the end of the test (`rm`), unless the plan keeps them.

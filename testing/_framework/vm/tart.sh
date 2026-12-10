#!/usr/bin/env bash
# macOS VMs with Tart, for Mac tests that don't need the real Mac: fleetd installs, scripts, software, policies,
# profiles through a local Fleet. Apple's licence allows two macOS VMs at a time on one Mac.
# A VM can't join ABM or use a real APNs certificate, so ADE and MDM enrollment through Apple stay on real hardware.
# Install once: brew install cirruslabs/cli/tart. Tart has a fair-source licence; check it fits how you use it.
#
# Usage: tart.sh up <name> [image]          clone and boot headless (default ghcr.io/cirruslabs/macos-tahoe-base:latest)
#        tart.sh ip <name>                  the VM's address (user admin, password admin on Cirrus Labs images)
#        tart.sh ssh <name> <command...>    run a command over ssh
#        tart.sh install <name> <fleetd .pkg>
#        tart.sh stop <name> | rm <name> | ls
# The VM reaches this Mac at 192.168.64.1, so a local Fleet is https://192.168.64.1:8412.
# Names get a "lab-" prefix, so ls and rm never touch other VMs.
set -euo pipefail
command -v tart >/dev/null || { echo "Tart is not installed: brew install cirruslabs/cli/tart" >&2; exit 1; }
n() { echo "lab-$1"; }
D="${FLEET_LAB_DIR:-$HOME/.fleet-lab}/tart"; mkdir -p "$D"
# Cirrus Labs base images ship with this known login. The VM is reachable from this Mac only.
sshv() { local ip; ip=$(tart ip "$(n "$1")"); shift
  sshpass -p admin ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "admin@$ip" "$@"; }

case "${1:-}" in
  up)
    name="${2:?usage: tart.sh up <name> [image]}"
    tart list --quiet | grep -qx "$(n "$name")" || tart clone "${3:-ghcr.io/cirruslabs/macos-tahoe-base:latest}" "$(n "$name")"
    nohup tart run "$(n "$name")" --no-graphics >"$D/$name.log" 2>&1 &
    echo $! > "$D/$name.pid"
    for _ in $(seq 1 60); do tart ip "$(n "$name")" >/dev/null 2>&1 && break; sleep 5; done
    echo "$name up at $(tart ip "$(n "$name")")" ;;
  ip)      tart ip "$(n "${2:?name}")" ;;
  ssh)     command -v sshpass >/dev/null || { echo "brew install sshpass, or add your ssh key to the VM" >&2; exit 1; }
           name="${2:?usage: tart.sh ssh <name> <command...>}"; shift 2; sshv "$name" "$@" ;;
  install)
    name="${2:?usage: tart.sh install <name> <pkg>}"; pkg="${3:?pkg}"
    ip=$(tart ip "$(n "$name")")
    sshpass -p admin scp -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR "$pkg" "admin@$ip:/tmp/fleetd.pkg"
    sshv "$name" "echo admin | sudo -S installer -pkg /tmp/fleetd.pkg -target /" ;;
  stop)    tart stop "$(n "${2:?name}")" ;;
  rm)      tart stop "$(n "${2:?name}")" 2>/dev/null || true; tart delete "$(n "$2")" ;;
  ls)      tart list | awk 'NR==1 || $2 ~ /^lab-/' ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

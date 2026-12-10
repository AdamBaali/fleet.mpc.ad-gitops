#!/usr/bin/env bash
# Linux hosts as Docker containers: seconds to start, about 150 MB each, and gone with one command.
# Good for enrollment, scripts, software inventory, policies and reports. Not for anything that needs systemd,
# a kernel of its own, a desktop session, disk encryption, or a reboot: use a Lima VM (vm/lima.sh) for those.
#
# Usage: linux-docker.sh up <name> [image] [fleetd .deb or .rpm]   start a container (default image ubuntu:24.04);
#                                                                  with a package, install it and start orbit
#        linux-docker.sh exec <name> <command...>                  run a command as root
#        linux-docker.sh facts <name>                              hosts/host-facts.sh output, for the S-0 evidence item
#        linux-docker.sh orbit-log <name>                          the last 50 lines orbit wrote
#        linux-docker.sh ls                                        lab containers
#        linux-docker.sh rm <name>                                 delete the container (the Fleet host record stays)
#
# Containers carry the label fleet-lab=1, so ls and cleanup never touch other containers.
# Build the package with bin/build-fleetd.sh --host-url https://host.docker.internal:8412 for the local server.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
c() { echo "fleet-lab-$1"; }

start_orbit() { # name
  # No systemd in a container, so do what orbit.service does: load its EnvironmentFile and run ExecStart.
  docker exec -d "$(c "$1")" sh -c 'set -a; . /etc/default/orbit; exec /opt/orbit/bin/orbit/orbit >>/var/log/orbit.log 2>&1'
}

case "${1:-}" in
  up)
    name="${2:?usage: linux-docker.sh up <name> [image] [package]}"; image="${3:-ubuntu:24.04}"; pkg="${4:-}"
    # A stable hostname and machine-id give Fleet one host record across restarts of the same container.
    docker run -d --name "$(c "$name")" --hostname "$name" --label fleet-lab=1 \
      --add-host host.docker.internal:host-gateway "$image" sleep infinity >/dev/null
    docker exec "$(c "$name")" sh -c '
      [ -s /etc/machine-id ] || cat /proc/sys/kernel/random/uuid | tr -d - > /etc/machine-id
      if command -v apt-get >/dev/null; then apt-get -qq update && DEBIAN_FRONTEND=noninteractive apt-get -qq install -y ca-certificates curl >/dev/null
      elif command -v dnf >/dev/null; then dnf -q -y install ca-certificates curl-minimal procps-ng >/dev/null 2>&1 || dnf -q -y install ca-certificates procps-ng >/dev/null; fi'
    if [ -n "$pkg" ]; then
      docker cp "$pkg" "$(c "$name")":/tmp/fleetd.pkg
      case "$pkg" in
        *.deb) docker exec "$(c "$name")" sh -c 'dpkg -i /tmp/fleetd.pkg >/tmp/install.log 2>&1 || (cat /tmp/install.log; exit 1)' ;;
        *.rpm) docker exec "$(c "$name")" sh -c 'rpm -i /tmp/fleetd.pkg >/tmp/install.log 2>&1 || (cat /tmp/install.log; exit 1)' ;;
        *) echo "package must be .deb or .rpm" >&2; exit 2 ;;
      esac
      start_orbit "$name"
      echo "$name: fleetd installed, orbit started (wait for it with: fleet-api.sh wait-host $name)"
    else
      echo "$name: running $image"
    fi ;;
  exec)  name="${2:?usage: linux-docker.sh exec <name> <command...>}"; shift 2; docker exec "$(c "$name")" "$@" ;;
  facts) docker exec -i "$(c "${2:?name}")" bash -s < "$here/host-facts.sh" ;;
  orbit-log) docker exec "$(c "${2:?name}")" tail -n 50 /var/log/orbit.log ;;
  orbit-restart) docker exec "$(c "${2:?name}")" sh -c 'pkill -f /opt/orbit/bin || true'; sleep 2; start_orbit "$2" ;;
  ls)    docker ps -a --filter label=fleet-lab=1 --format '{{.Names}}\t{{.Image}}\t{{.Status}}' | sed 's/^fleet-lab-//' ;;
  rm)    docker rm -f "$(c "${2:?name}")" >/dev/null && echo "removed $2" ;;
  *) sed -n '2,16p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

#!/usr/bin/env bash
# Linux VMs with Lima (Apple Virtualization framework): a real kernel and systemd, for tests a container can't
# do (systemd units, reboots, disk encryption, kernel or package-manager behaviour, desktop sessions with a GUI template).
# Install once: brew install lima. Images come from Lima's own templates and are cached after the first start.
#
# Usage: lima.sh up <name> [template] [cpus] [memory GiB]   start a VM (default ubuntu-24.04, 2 CPUs, 2 GiB)
#        lima.sh install <name> <fleetd .deb or .rpm>       copy the package in and install it with systemd
#        lima.sh exec <name> <command...>                   run a command (sudo inside for root)
#        lima.sh facts <name>                               hosts/host-facts.sh output, for the S-0 evidence item
#        lima.sh stop <name> | rm <name> | ls
# Templates: limactl start --list-templates (for example ubuntu-24.04, debian-12, fedora, rocky-9, archlinux).
# The VM reaches this Mac at host.lima.internal, so a local Fleet is https://host.lima.internal:8412.
# Names get a "lab-" prefix, so ls and rm never touch VMs made for other work.
set -euo pipefail
here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
command -v limactl >/dev/null || { echo "Lima is not installed: brew install lima" >&2; exit 1; }
n() { echo "lab-$1"; }

case "${1:-}" in
  up)
    name="${2:?usage: lima.sh up <name> [template] [cpus] [memory GiB]}"
    # --tty=false answers Lima's prompts with defaults, so the start runs unattended.
    limactl start --name="$(n "$name")" "template:${3:-ubuntu-24.04}" --cpus "${4:-2}" --memory "${5:-2}" --tty=false
    echo "$name up ($(limactl list "$(n "$name")" --format '{{.Arch}} {{.Status}}'))" ;;
  install)
    name="${2:?usage: lima.sh install <name> <package>}"; pkg="${3:?package}"
    limactl copy "$pkg" "$(n "$name")":/tmp/fleetd.pkg
    case "$pkg" in
      *.deb) limactl shell "$(n "$name")" -- sudo dpkg -i /tmp/fleetd.pkg ;;
      *.rpm) limactl shell "$(n "$name")" -- sudo rpm -i /tmp/fleetd.pkg ;;
      *) echo "package must be .deb or .rpm" >&2; exit 2 ;;
    esac
    limactl shell "$(n "$name")" -- systemctl is-active orbit ;;
  exec)  name="${2:?usage: lima.sh exec <name> <command...>}"; shift 2; limactl shell "$(n "$name")" -- "$@" ;;
  facts) limactl shell "$(n "${2:?name}")" -- bash -s < "$here/hosts/host-facts.sh" ;;
  stop)  limactl stop "$(n "${2:?name}")" ;;
  rm)    limactl delete --force "$(n "${2:?name}")" ;;
  ls)    limactl list --format '{{.Name}}\t{{.Status}}\t{{.Arch}}\t{{.CPUs}} CPU\t{{.Memory}}' | awk -F'\t' '$1 ~ /^lab-/ {sub(/^lab-/, "", $1); print}' OFS='\t' ;;
  *) sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//'; exit 2 ;;
esac

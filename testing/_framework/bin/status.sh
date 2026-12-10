#!/usr/bin/env bash
# One-page status of the shared Mac lab, so a session working on one test can see what the others are using.
# Read-only. Usage: testing/_framework/bin/status.sh   (run from anywhere)
T="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
echo "== $(date '+%F %T')  project status files (each <project>/STATUS.md; the owning session updates its own)"
for f in "$T"/*/STATUS.md; do [ -f "$f" ] || continue; echo; echo "--- $(basename "$(dirname "$f")")"; sed -n '1,/^## Now/p' "$f" | cut -c1-200 | head -30; sed -n '/^## Now/,/^## /p' "$f" | sed '/^## [^N]/d' | head -6; done
F="$T/_framework"
echo; echo "== local Fleet (local/fleet-local.sh)"; "$F/local/fleet-local.sh" status 2>/dev/null | sed 's/^/  /'
echo; echo "== lab hosts: Docker containers, Lima and Tart VMs (installed tools only)"
command -v docker >/dev/null && docker info >/dev/null 2>&1 && docker ps -a --filter label=fleet-lab=1 --format "docker  {{.Names}}  {{.Status}}" | sed "s/fleet-lab-//; s/^/  /"
command -v limactl >/dev/null && limactl list --format '  lima    {{.Name}}  {{.Status}}  {{.CPUs}} CPU {{.Memory}}' 2>/dev/null | grep ' lab-'
command -v tart >/dev/null && tart list 2>/dev/null | awk '$2 ~ /^lab-/{print "  tart    "$2"  "$NF}'
# UTM stays only for BitLocker tests, which need its TPM (guides/windows-hosts.md).
[ -x /Applications/UTM.app/Contents/MacOS/utmctl ] && /Applications/UTM.app/Contents/MacOS/utmctl list 2>/dev/null | awk 'NR>1{print "  utm     "$2"  "$3}'
echo; echo "== memory (lab budget: guides/lab-capacity.md)"; memory_pressure 2>/dev/null | awk '/free percentage/{print "  "$NF" free"}'; sysctl -n hw.memsize | awk '{printf "  %d GB installed\n", $1/1073741824}'
echo; echo "== QEMU VMs (~/Documents/fleet-lab/vm) and base disks"; for p in "$HOME"/Documents/fleet-lab/vm/*/pid; do [ -f "$p" ] || continue; n=$(basename "$(dirname "$p")"); kill -0 "$(cat "$p")" 2>/dev/null && echo "  running  $n" || echo "  stopped  $n"; done; ls "$HOME"/Documents/fleet-lab/base/*.qcow2 2>/dev/null | sed 's|^|  base     |' || echo "  no base disk: see testing/_framework/vm/README.md, Base disk"
echo; echo "== free disk"; df -h /System/Volumes/Data | tail -1 | awk '{print "  "$4" free of "$2}'
echo; echo "== listening lab ports (AirPlay 7000, SSH 22, local Fleet 8412, its MySQL 3316, dev servers)"; lsof -nP -iTCP -sTCP:LISTEN 2>/dev/null | awk 'NR>1 && ($9 ~ /:(7000|8000|8080|8412|9032|22|3316)$/){print "  "$1" "$9}' | sort -u | head -8
echo; echo "== latest commits per project folder"
for d in "$T"/*/; do n=$(basename "$d"); [ "${n:0:1}" = "_" ] && continue; printf '  %-28s ' "$n"; git -C "$T" log -1 --format='%ar: %s' -- "$n" 2>/dev/null | cut -c1-80; done

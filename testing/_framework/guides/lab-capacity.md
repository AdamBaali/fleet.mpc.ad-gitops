# Lab capacity

The lab Mac has 48 GB of memory. Plan for about 40 GB of test load and leave the rest to macOS, Claude Code and a browser.
`bin/status.sh` shows what is running and how much memory is free.


## Cost of each piece

| Piece | Memory | CPU | Start time | Notes |
|---|---|---|---|---|
| macOS, Claude Code, browser | 8 to 10 GB | | | Leave this free |
| Docker Desktop VM | 8 GB (its setting) | | | Holds the local Fleet and every container |
| Local Fleet (`local/fleet-local.sh`) | about 1.5 GB inside Docker | 1 core | about 30 s, 1 min first time | MySQL, Redis, Fleet |
| Linux container (`hosts/linux-docker.sh`) | about 150 MB inside Docker | | about 7 s with fleetd | Many fit |
| Simulated hosts (`fleet-local.sh sim`) | about 1 MB per host | light | seconds | 1,000 hosts fit on a laptop |
| Lima VM (`vm/lima.sh`) | 2 GB default | 2 | about 1 min, longer on first image download | Real kernel and systemd |
| Windows 11 VM (`vm/qemu-boot.sh`) | 6 to 8 GB | 4 | 1 to 2 min | Linked clone of a base disk |
| Tart macOS VM (`vm/tart.sh`) | 6 to 8 GB | 4 | 1 to 2 min | Two at a time, under Apple's licence |


## A full day's budget (about 40 GB)

| Load | Memory |
|---|---|
| Docker: local Fleet, 10 containers, 500 simulated hosts | 8 GB |
| 2 Windows VMs | 14 GB |
| 3 Lima VMs | 6 GB |
| 1 Tart macOS VM | 8 GB |
| Total | 36 GB |

Two Tart VMs and two Windows VMs at once is about 30 GB of VMs alone: drop the Lima VMs or stop Docker for that.


## Rules

- Start a VM only when a container or simulated host can't do the test. Containers cost one-fortieth of a VM.
- Stop VMs at the end of each test (`rm` or `stop`). `status.sh` lists what is left.
- Two Claude sessions can share one local Fleet: give each its own fleet (`fleet-api.sh send POST /api/v1/fleet/fleets`).
- Docker Desktop's memory setting caps everything in Docker. Raise it (Settings, Resources) before a big simulation.
- Disk: Windows base disks are about 20 GB each and Tart images about 25 GB. Check `df -h` before pulling a new image.

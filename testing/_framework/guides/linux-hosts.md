# Linux hosts

| Test needs | Use |
|---|---|
| Enrollment, scripts, software inventory, policies, reports | Docker: `hosts/linux-docker.sh up <name> [image] [package]`. Seconds to start, about 150 MB each. |
| systemd, a reboot, disk encryption, kernel or package-manager behaviour | Lima VM: `vm/lima.sh up <name> [template]`. A real kernel, 2 CPUs and 2 GiB by default. |
| A desktop session or fleetd dialogs | Lima with a desktop installed, or a QEMU VM like the Windows lab. |
| Load: hundreds of hosts reporting at once | Simulated hosts: `local/fleet-local.sh sim <count> ubuntu_22.04` ([local-fleet.md](local-fleet.md)). |

Facts for the first evidence item: `hosts/linux-docker.sh facts <name>` or `vm/lima.sh facts <name>` (both run
`hosts/host-facts.sh`).

## Docker
- `hosts/linux-docker.sh up u1 ubuntu:24.04 private/fleetd-<fleet>-deb-arm64.deb` installs fleetd and starts orbit.
  There is no systemd in a container, so the script runs orbit the way `orbit.service` does: it loads
  `/etc/default/orbit` and runs `/opt/orbit/bin/orbit/orbit`.
- Images that work: `ubuntu:24.04`, `ubuntu:22.04`, `debian:12`, `fedora:41`, `rockylinux:9`.
- The hostname is the name you give, so `fleet-api.sh wait-host u1` finds it.
- Fleet shows no orbit version until the first detail refresh (up to an hour). To fill it at once:
  `fleet-api.sh send POST /api/v1/fleet/hosts/<id>/refetch`.
- `hosts/linux-docker.sh orbit-log u1` shows what orbit wrote. `orbit-restart u1` restarts it after a config change.
- A container shares the Mac's Docker VM kernel (`linuxkit`), so kernel versions and `systemd-detect-virt` are not
  what a customer host reports.

## Lima
- Install once: `brew install lima`. `vm/lima.sh up u1` starts Ubuntu 24.04. Other templates: `limactl start --list-templates`.
- `vm/lima.sh install u1 <package>` installs with dpkg or rpm, and systemd starts orbit as on a real host.
- The VM reaches this Mac at `host.lima.internal`. For a local Fleet, build the package with
  `--host-url https://host.lima.internal:8412`.
- Lima shares your home folder read-only inside the VM. Keep evidence on the Mac side and copy it in with `limactl copy`.

## fleetd
`bin/build-fleetd.sh --fleet <id> --type deb|rpm --arch arm64 [--host-url URL]` reads the enroll secret from Fleet and
writes the package to `private/`. Other options: [fleet-and-packages.md](fleet-and-packages.md).
Paths: `/opt/orbit/bin/orbit/linux/stable/orbit` on amd64, `linux-arm64` on arm64, and `/opt/orbit/identifier`.

## Ground truth
`testing/servicenow-itam-38864/scripts/gt-lib.sh` records each event (`GT_DIR`, `GT_HOST`), and `gt-linux.sh install|open|upgrade|uninstall|reinstall|facts` drives apt, dnf, or rpm-ostree. Compare the record with what Fleet reports. On Linux, DEB `list_changed` and RPM `install_time` move on each upgrade.

## Older VMs
Projects before December 2026 used UTM VMs (ISO, cloud-init or kickstart). On macOS 27, Claude Code can't read UTM's
folder (`~/Library/Containers/com.utmapp.UTM`), so new tests use Docker or Lima. `testing/linux-luks-54871/` keeps the
Fedora kickstart (`tests/gen-fedora-ks.py`) for a LUKS test that needs an installer.

## Gotchas
- A red "Apply latest configuration to Fleet" run can be an empty enroll-secret repository secret.
- Scripts that source `ev.sh` lose their own `HERE`. Use another name.
- Test customer SQL with the `mysql` client, not only Go tests. The local Fleet publishes MySQL on `127.0.0.1:3316`.

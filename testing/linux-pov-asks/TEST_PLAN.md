# Test plan: Linux proof of value, customer asks

Issue: several, per test · Owner: Adam · Environment: local Fleet 5.0.0 Premium, fleetd 1.65.0, Docker and Lima on the Mac · Started: 2026-12-17

## Scope
One test per customer ask from the 2 Dec call and the written questions (see BRIEF.md). Every test runs at the
customer's versions on a local server, never on fleet.mpc.ad. Each test that checks a workaround has a negative control.

## Environment
| Item | Value |
|---|---|
| Fleet | `local/fleet-local.sh up v5.0.0`, https://localhost:8412, Premium |
| Fleets | `linux-a`, `linux-b`, `linux-c` (three fleets, like the customer), no enroll secret on `linux-c` |
| Hosts | Docker: ubuntu:24.04, debian:12. Lima: debian-12, ubuntu-24.04. QEMU with swtpm for T-12. |
| fleetd | `bin/build-fleetd.sh --type deb --host-url https://host.docker.internal:8412` (Lima: host.lima.internal) |
| Lab differences from production | Self-hosted, not Fleet Cloud. Server settings such as `FLEET_OSQUERY_AI_SESSION_MAX_TOOL_CALLS` are ours to set here, Fleet's on Cloud. |

## Tests
| ID | Test | Steps | Expected | Pass when |
|---|---|---|---|---|
| T-1 | Linux-only UI walk | 1. Enroll 2 Linux hosts in `linux-a`. 2. Open every tab under Controls, OS settings, Software and Settings for that fleet. 3. Screenshot each with `ev_shot`. | Many pages ask for MDM or Apple setup with no Linux note | A table lists every page as Linux works / not supported shown / asks for MDM |
| T-2 | GitOps relative paths | 1. In a scratch copy, put a script at `lib/linux/scripts/t2.sh` and reference it from `fleets/linux-a.yml` as `../lib/linux/scripts/t2.sh`. 2. `fleetctl gitops --dry-run`. 3. Control: reference it as `lib/linux/scripts/t2.sh`. | Step 2 passes, the control fails to find the file | Both outcomes match |
| T-3 | Label for "fleet X or Y" | 1. Global dynamic label `ubuntu-24`. 2. Use it in `labels_include_any` on a policy in `linux-a` and `linux-b`. 3. Look for any osquery table or host vital that carries the fleet name. | Labels can't use the fleet as a condition; a global label works in each fleet | The record shows both, with dry-run and API output |
| T-4 | Exclude hosts from a policy fix | 1. Policy "app at version 2.1" with a script fix in `linux-a`, `labels_exclude_any: [pinned-app]`. 2. Manual label `pinned-app` on host A only. 3. Make the policy fail on A and B. | B runs the script, A does not; A still reports | Activity shows the script on B only |
| T-5 | 200 dynamic labels | 1. Baseline: 3 hosts, 0 custom labels, sample osqueryd CPU and RSS every minute for 1 h. 2. Add 200 dynamic labels via GitOps. 3. Sample again for 1 h. | Small change, within watchdog limits | Averages and peaks recorded; pass if within 10 percent or watchdog never trips |
| T-6 | Auto-update vs `dpkg --verify` | 1. Build the .deb pinned to an older orbit and osqueryd channel. 2. Install on debian:12 and ubuntu:24.04. 3. `dpkg --verify fleet-osquery`, list `/opt/orbit` with hashes. 4. Unpin, let fleetd update. 5. Repeat step 3. | Updates are written to new paths under `/opt/orbit`; package files may be unchanged but no longer used | Before and after listings saved; record which files changed and which binary runs |
| T-7 | Updates off, upgrade by apt | 1. Build with `--disable-updates` at the older version. 2. Install, wait 1 h, check versions. 3. Build the newer version with `--disable-updates`, `apt install ./new.deb`. 4. `dpkg --verify`, host record. | No change in step 2; step 3 upgrades; one host record | Versions, host ID and a clean `dpkg --verify` recorded |
| T-8 | Upgrade through Fleet software | 1. Host from T-7 at the older version. 2. Upload the newer .deb as a custom package to `linux-a`. 3. Install from Fleet. | Install succeeds and fleetd reconnects | Host shows the new versions in Fleet within 15 min |
| T-9 | Wi-Fi by script | 1. Lima ubuntu-24.04 with NetworkManager. 2. Script writes `/etc/NetworkManager/system-connections/lab.nmconnection` (mode 600) and reloads. 3. Policy checks the file. 4. Run the script twice. | Policy passes after the first run; second run changes nothing | Policy result and file hash recorded |
| T-10 | SentinelOne pattern | 1. Stand-in .deb that writes a marker file and reads a token. 2. Fleet secret variable `FLEET_SECRET_S1_TOKEN`. 3. Policy "agent installed" with an install script that passes the token. | Policy fails, script installs, policy passes | Token absent from script output, activity and API responses |
| T-11 | Certificate from own CA | 1. Stand-in CA in Docker with a token-protected HTTP API. 2. Script with `$FLEET_SECRET_CA_TOKEN` requests a cert. 3. Policy fails when the cert expires within 30 days. | Cert and key under `/etc/ssl/lab/`, key mode 600 | Files, rights and policy result recorded; token not shown |
| T-12 | TPM endorsement key | 1. QEMU VM with swtpm, Ubuntu 24.04, tpm2-tools. 2. Host details in Fleet: TPM fields. 3. Script `tpm2_readpublic` on the EK handle; report on any TPM table. | Fleet shows little TPM data; a script can read the EK public key | What Fleet shows and what the script returns, recorded |
| T-13 | Ubuntu CVE counts | 1. ubuntu:24.04 with two old `linux-image-*` packages and `libmozjs-115`. 2. Let vulnerability processing run. 3. Count CVEs, filter on fixed versions. 4. `apt autoremove --purge`, count again. 5. Compare named CVEs with Ubuntu's tracker. | Count drops after the purge | Counts and the named CVE rows recorded, with feed timestamps |
| T-14 | LUKS escrow on Debian | 1. Lima debian-12 with LUKS2 on LVM. 2. Turn on disk encryption for the fleet. 3. Watch escrow. 4. Policy on the `disk_encryption` table. | Escrow refused with 400 on Debian; the policy passes on the encrypted VM and fails on an unencrypted control | Server log line, host status and policy results recorded |
| T-15 | AI session settings | 1. Start an AI session on a host. 2. Set `ai_sessions_disabled: true`. 3. Read stored sessions through the API. 4. Set the tool-call limit to 0 and try again. | Settings stop new sessions; stored ones stay until they expire | What each setting stops, recorded with API output |
| T-16 | Re-enrollment by UUID | 1. Enroll Lima debian-12. 2. Purge fleetd and `/opt/orbit`, reinstall. 3. Repeat with `osquery_host_identifier: instance`, then with `enroll_cooldown`. | Default reuses the host record; `instance` makes a new one; cooldown delays | Host IDs and enroll times for each run |
| T-17 | Enroll secret banner | 1. `linux-c` with no secret. 2. Open the fleet's hosts page and the add hosts dialog. 3. Enroll a host with the global secret. | Banner shows; host lands in Unassigned | Screenshots and the host's fleet recorded |

## Out of scope / not tested
- The customer's Cloud instance and their own CA. Stand-ins are used and named as such in RESULTS.md.
- C-2 (example scripts): a pointer, no test.

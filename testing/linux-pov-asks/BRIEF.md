# Brief: Linux proof of value, customer asks

Issue: several (listed per test) · Customer: label to confirm (none found in fleetdm/fleet) · Fleet version to test: 5.0.0, fleetd 1.65.0 (Fleet Cloud) · Written: 2026-12-17

## Background
A Linux-only customer runs a proof of value on a Fleet Cloud instance until the end of January. Hosts are mostly
Ubuntu (24.04, moving to 26.04) with some Debian. They use three fleets and their own Debian package for fleetd.
Two calls so far (20 Nov intro, 2 Dec follow-up), plus written questions between calls. A prep doc with answers
exists for the next call. Names, links and call times: private/CONTEXT.md.

## The ask
Test every question the customer asked, on the release they run, so the answers we give are backed by evidence.
Where the answer is "not supported", show what the customer sees and what the best workaround does.

## What the customer asked

On the 2 Dec call (time into the recording):

| # | Time | Ask | Tests |
|---|---|---|---|
| C-1 | 05:10, 08:28 | Hide everything that is not Linux in the UI. At least say "not supported on Linux" instead of "turn on MDM". | T-1 |
| C-2 | 10:24 | Is there a library of example scripts? | none (pointer) |
| C-3 | 13:36 | Are GitOps file paths relative to the repo or the server? | T-2 |
| C-4 | 22:58 to 28:10 | No fleet hierarchy. Can a global label target hosts in fleet X or Y? | T-3 |
| C-5 | 31:14 | Keep some hosts out of a policy's automatic fix (pinned app versions). | T-4 |
| C-6 | 32:31 | What do 100 to 200 dynamic labels cost on the host (CPU, disk)? | T-5 |
| C-7 | 36:15 to 45:11 | Ship fleetd as their own Debian package, update it only by apt, and keep `dpkg --verify` clean. Does an update replace package files? | T-6, T-7, T-8 |
| C-8 | 46:11 | Deploy Wi-Fi settings and SentinelOne on Linux. | T-9, T-10 |
| C-9 | 47:15, 52:40 | Client certificates from their own CA (web services API on an internal server, no SCEP or EST). | T-11 |

In writing, from the prep doc (not on any recording):

| # | Ask | Tests |
|---|---|---|
| W-1 | Expose the TPM endorsement key, for their certificate tooling and an allow list. | T-12 |
| W-2 | Why Ubuntu hosts show thousands of CVEs, and what to tell the security officer. | T-13 |
| W-3 | Disk encryption key escrow on Debian. | T-14 |
| W-4 | Stored AI sessions: can they be turned off or kept to metadata? | T-15 |
| W-5 | A reinstalled host re-enrolls by hardware UUID. Can that be blocked or approved? | T-16 |
| W-6 | Hide the enroll secret banner when a fleet has no secret. | T-17 |
| W-7 | Linux-only UI (same as C-1). | T-1 |

## Lab needed
| Item | Have it? | Notes |
|---|---|---|
| Fleet | yes, local | `local/fleet-local.sh up v5.0.0`. No change to fleet.mpc.ad. |
| Hosts | Docker on the Mac | ubuntu:24.04, debian:12 for T-2 to T-8, T-10, T-11, T-13, T-15 |
| Hosts | Lima on the Mac | debian-12 (LUKS2 on LVM), ubuntu-24.04 with NetworkManager, for T-9, T-14, T-16 |
| Hosts | VM with a virtual TPM | T-12 only. Lima can't add a TPM, so QEMU with swtpm (`vm/qemu-install.sh`). |
| Other | network to updates.fleetdm.com | T-6 to T-8 need fleetd's update server. |
| Other | SentinelOne package and site token | T-10. Lab has none: test the pattern with a stand-in package unless you have a trial. |

## Plan
| ID | Test | Pass when | Runs by | Est. time |
|---|---|---|---|---|
| T-1 | Linux-only UI walk | Every Controls and Settings page in a fleet with only Linux hosts is recorded as Linux works / says not supported / asks for MDM | agent with Chrome, or you | 30 min |
| T-2 | GitOps relative paths | `fleetctl gitops --dry-run` resolves `path:` relative to the YAML file that holds it, and fails for a path relative to the repo root | agent now | 15 min |
| T-3 | Label for "fleet X or Y" | Record what works: a global label used in two fleets' policies, and whether any label query can see the host's fleet | agent now | 30 min |
| T-4 | Exclude hosts from a policy fix | Host with label `pinned-app` fails the policy and its script does not run; control host runs it | agent now | 30 min |
| T-5 | 200 dynamic labels | osqueryd CPU and memory with 200 labels stay within 10 percent of the 0-label baseline over 1 hour, or the difference is recorded | overnight queue | 2.5 h |
| T-6 | Auto-update vs `dpkg --verify` | Record which package files change after fleetd updates itself, and which binary runs | agent on the Mac | 1 h |
| T-7 | Updates off, upgrade by apt | With `--disable-updates`, versions stay put for 1 h; `apt install` of a newer package upgrades in place, same host record, `dpkg --verify` clean | agent on the Mac | 1 h |
| T-8 | Upgrade through Fleet software | The newer fleetd .deb uploaded as a custom package installs from Fleet on a host with updates off | agent on the Mac | 45 min |
| T-9 | Wi-Fi by script | A script writes a NetworkManager connection; policy detects it; a second run changes nothing | agent on the Mac (Lima) | 45 min |
| T-10 | SentinelOne pattern | Policy "agent installed" fails, installs the package with the site token from a Fleet secret variable, then passes; token never shows in output or activity | agent now (stand-in) / you (real package) | 45 min |
| T-11 | Certificate from own CA | Script with a Fleet secret variable requests a cert from a stand-in CA in Docker; cert and key land with root-only rights; renewal policy fails 30 days before expiry | agent now | 1 h |
| T-12 | TPM endorsement key | Record which TPM fields Fleet shows, and whether a script or report can read the EK public key | you (VM with swtpm) | 1 h |
| T-13 | Ubuntu CVE counts | Record counts before and after `apt autoremove --purge` of old kernels; check named CVEs against Ubuntu's tracker | overnight queue (needs vuln feeds) | 3 h |
| T-14 | LUKS escrow on Debian | Escrow on Debian 12 fails with 400 on 5.0.0 (record it); a `disk_encryption` policy reports encrypted hosts correctly | agent on the Mac (Lima) | 1.5 h |
| T-15 | AI session settings | Record what each setting stops, and whether stored sessions stay readable after it is set | agent now | 30 min |
| T-16 | Re-enrollment by UUID | Reinstalled host: record same or new host record with default settings, `osquery_host_identifier: instance`, and `enroll_cooldown` | agent on the Mac (Lima) | 1 h |
| T-17 | Enroll secret banner | Record where the banner shows when a fleet has no secret, and that hosts enroll into Unassigned with the global secret | agent with Chrome, or you | 20 min |

## Not covered
- C-2 (script library): no test. Point to `docs/solutions` and the `it-and-security` folder in the Fleet repo.
- The 20 Nov intro asks (efficient Ubuntu and Debian provisioning, NixOS, RBAC per business area, architecture and
  security docs): no test asked for. Provisioning is covered by T-6 to T-8.
- Anything on the customer's own Cloud instance. All tests use a local Fleet 5.0.0.

## Questions for you
- Which customer label to use in committed files? None turned up in fleetdm/fleet.
- Do you have a SentinelOne trial package for T-10? Without it, T-10 uses a stand-in package.

## After approval
Agents run the "agent now" tests in parallel, the queue runs T-5 and T-13, and you do T-12 and any UI walk.
No test changes fleet.mpc.ad. About 4 Claude sessions on Sonnet.

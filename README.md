# fleet.mpc.ad GitOps

GitOps configuration for the lab Fleet at `https://fleet.mpc.ad`, plus the testing that goes with it.
A push to `main` applies the configuration to Fleet (`.github/workflows/workflow.yml`).


## Layout

| Path | What it is |
| --- | --- |
| `default.yml` | Global settings: org settings, certificate authorities, global policies and reports |
| `fleets/<name>.yml` | One file per fleet: its policies, reports, software, settings and enroll secret |
| `fleets/<name>/` | That fleet's own documentation and helper files (not read by GitOps) |
| `lib/<platform>/...` | Shared building blocks the fleet files point to: policies, reports, scripts, profiles, software |
| `testing/<project>/` | One folder per test project: plan, results, generated `EVIDENCE.md`, raw evidence, lab setup |
| `testing/<project>/private/` | Internal notes for that project (customer names, Slack and ticket links). Git ignores it |
| `testing/_framework/` | The reusable testing method: templates, helpers, host guides (Windows, Linux, macOS, phones), the evidence index builder |
| `.claude/skills/` | Claude Code skills: `fleet-gitops` and the `fleet-test-*` skills for the testing method |
| `extensions/` | The Windows YellowKey osquery extension source |
| `tools/end-user-transparency/` | Mac app that shows the user every Fleet report on their Mac, its results, and a Claude explanation |
| `.github/workflows/` | `workflow.yml` applies the configuration. `duo-sync*.yml` sync Fleet hosts to Duo for the Ping Duo Lab |


## Fleets

| Fleet | Purpose | Config | Docs |
| --- | --- | --- | --- |
| Ping Duo Lab | Test the PingFederate and Duo guides (fleetdm/fleet#54654) | `fleets/ping-duo-lab.yml` | `fleets/ping-duo-lab/`, `testing/conditional-access-54654/` |
| 🐧 Flock to Fedora | Linux atomic, OpenClaw and Windows YellowKey assets | `fleets/flock-to-fedora.yml` | `fleets/flock-to-fedora/` |
| Linux LUKS Lab | Test Linux disk encryption behavior (fleetdm/fleet#54871) | `fleets/linux-luks-lab.yml` | `testing/linux-luks-54871/` |
| iOS Google Lab | Test the Google conditional access guide for iPhones (fleetdm/fleet#55107) | `fleets/ios-google-lab.yml` | `testing/google-ca-55107/` |
| Windows BitLocker Lab | Test BitLocker PIN with a custom disk encryption profile (fleetdm/fleet#42318) | `fleets/windows-bitlocker-lab.yml` | `fleets/windows-bitlocker-lab/`, `testing/bitlocker-pin-42318/` |
| Power Nap Lab | Test installs and scripts on a sleeping Mac laptop (fleetdm/fleet#46924) | `fleets/power-nap-lab.yml` | `fleets/power-nap-lab/`, `testing/power-nap-46924/` |
| ServiceNow ITAM Lab | Test software fields for a ServiceNow ITAM export (fleetdm/fleet#38864) | `fleets/servicenow-itam-lab.yml` | `fleets/servicenow-itam-lab/`, `testing/servicenow-itam-38864/` |
| Windows Reset Lab | Test resetting a Windows host set up with a provisioning package, with end user authentication on (fleetdm/fleet#55003) | `fleets/windows-reset-lab.yml` | `testing/ppkg-wipe-55003/` |
| android-pin-test-block0 | Android PIN at enrollment: PIN profile in the enrollment fleet, with an unblock message (fleetdm/fleet#57607) | `fleets/android-pin-test-block0.yml` | `testing/android-pin-57607/` |
| Temp Admin Lab | Test 20-minute admin rights on macOS: IT support approves with a saved script, the user runs it once from self-service | `fleets/temp-admin-lab.yml` | `testing/macos-temp-admin/` |
| Privileges Lab | Option 2 for 20-minute admin on macOS: SAP Privileges locked to a local group, IT support approves one grant with a saved script | `fleets/privileges-lab.yml` | `testing/macos-temp-admin/` |
| Home devices | Family Macs, kept apart from the lab fleets. Chrome HTTP/3 off and a unified log script for Wi-Fi trouble | `fleets/home-devices.yml` | `fleets/home-devices/` |
| Device IDs Lab | Report Intune and Entra device IDs on Windows hosts (fleetdm/fleet#44916) | `fleets/device-ids-lab.yml` | `testing/intune-entra-ids-44916/` |
| Package Identity Lab | Add a new version to a software title when only the filename changes (customer-cisneros-l) | `fleets/package-identity-lab.yml` | `testing/package-filename-identity/` |


## Test projects without a fleet

| Project | Purpose |
| --- | --- |
| `testing/mac-readiness/` | Fleet reports that check whether each Mac and its network are ready for managed deployment. The reports are global, in `default.yml` |
| `testing/app-suffix-34088/` | Diagnosis and tested SQL cleanup for macOS software names ending in ".app" (fleetdm/fleet#34088). Runs against Fleet's test database, not the lab Fleet |


## Adding a fleet or a test

1. Fleet: add `fleets/<name>.yml` (the `name:` must be unique), put shared files under `lib/`, and add
   `fleets/<name>/README.md` with the purpose, owner, and issue link.
2. Test project: copy `testing/_framework/templates/` into `testing/<project>/`, run the tests with
   `testing/_framework/bin/ev.sh`, and build `EVIDENCE.md` with `build-evidence-index.py`. See `testing/_framework/README.md`.
3. Pushes that only touch `testing/`, `fleets/<name>/`, or markdown don't start a live apply.


## Rules

This repository is public. Everything committed here can be read by anyone.

- Secrets live in GitHub repository secrets and are referenced as `$FLEET_*` variables. Nothing secret is committed.
- No customer or person names in committed files. Refer to a customer by its GitHub label (for example `customer-ufa`) and to requests by public issue numbers. Internal notes, Slack, ticket and call links go in `testing/<project>/private/`, which git ignores.
- PR titles, PR descriptions, and commit messages don't cite fleetdm/fleet issues: no `fleetdm/fleet#123` and no issue links. Each mention adds a permanent "mentioned this" link on the upstream issue, and GitHub keeps it even after the text is edited. Files in the repo can cite issues.
- Work on a branch and merge through a pull request. `main` applies to the lab Fleet.
- Docs and drafts follow Fleet's writing guide (`handbook/company/writing.md` in fleetdm/fleet). The short version is in `CLAUDE.md`.


## Lab CA retired

The lab CA for fleetdm/fleet#54654 (`LAB_CA`, step-ca behind a Cloudflare tunnel) is removed now that its testing is finished. Applies no longer
need Docker or the tunnel running. The repository secrets `FLEET_LAB_CA_SCEP_CHALLENGE` and `FLEET_SECRET_LAB_CA_THUMBPRINT` are unused.

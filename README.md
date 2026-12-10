# fleet.mpc.ad GitOps

This repository manages the lab Fleet at `https://fleet.mpc.ad` with GitOps, and holds the tests run against it.

- **Configuration:** YAML in this repo is the source of truth. A merge to `main` applies it to Fleet.
- **Testing:** each test project keeps its plan, results and evidence, so anyone can check a claim.
- **Agents:** Claude Code skills, and Fleet's own `fleet-gitops` skill, make changes and run tests the same way every time.


## How changes reach Fleet

```
branch ──► pull request ──► dry run (fleetctl gitops --dry-run) ──► merge ──► apply to fleet.mpc.ad
```

- `.github/workflows/workflow.yml` runs `gitops.sh`. Pull requests get a dry run only. A push to `main` applies.
- A nightly run at 06:00 UTC re-applies `main`, so changes made by hand in the Fleet UI don't last.
- Fleets missing from `fleets/` are deleted (`FLEET_DELETE_OTHER_FLEETS=true`). Their hosts move to Unassigned.
- Pushes that only touch `testing/`, `fleets/<name>/`, skills or markdown skip the apply.


## Layout

| Path | What it is |
| --- | --- |
| [`default.yml`](default.yml) | Global settings: org settings, certificate authorities, global policies and reports |
| [`fleets/`](fleets/) | One `<name>.yml` per fleet, with its policies, reports, software, settings and enroll secret. `fleets/<name>/` holds that fleet's docs, which GitOps doesn't read |
| [`lib/`](lib/) | Shared files the fleet files point to, by platform: policies, reports, scripts, profiles, software |
| [`testing/`](testing/) | One folder per test project, and the reusable method in [`testing/_framework/`](testing/_framework/) |
| [`.agents/skills/fleet-gitops/`](.agents/skills/fleet-gitops/) | Fleet's GitOps skill, copied from `fleetctl new`. Codex, Cursor, Copilot and Gemini read it here |
| [`.claude/skills/`](.claude/skills/) | Claude Code skills: the `fleet-gitops` entry point and the `fleet-test-*` testing skills |
| [`.github/`](.github/) | The apply workflow, the GitOps action, and the weekly skill check |


## Fleets

| Fleet | Purpose | Config |
| --- | --- | --- |
| Home devices | Family Macs, kept apart from lab tests. Chrome HTTP/3 off and a unified log script for Wi-Fi trouble | [`fleets/home-devices.yml`](fleets/home-devices.yml) |

Past lab fleets are retired. Git history keeps their files, and each test project keeps its evidence.
Start a new test on the local Fleet ([`local-fleet.md`](testing/_framework/guides/local-fleet.md)), and add a lab fleet
here only when a test needs real hosts on `fleet.mpc.ad`.


## Testing

Every test project follows [`testing/_framework/`](testing/_framework/README.md): a plan with expected results, runs
recorded with [`ev.sh`](testing/_framework/bin/ev.sh), window screenshots, and a generated `EVIDENCE.md` that links each
claim to its proof.

Start one in Claude Code with `/test-issue <issue link>`, or by hand:

```bash
testing/_framework/bin/new-project.sh <topic>-<issue number> "<title>"
```

Hosts come from Docker, Lima or QEMU on the lab Mac. The host guides cover
[Windows](testing/_framework/guides/windows-hosts.md), [Linux](testing/_framework/guides/linux-hosts.md),
[macOS](testing/_framework/guides/macos-hosts.md) and [phones](testing/_framework/guides/phones-and-video.md).

| Project | What it tests |
| --- | --- |
| [`android-pin-57607`](testing/android-pin-57607/) | Requiring a PIN at enrollment on company-owned Android hosts |
| [`app-suffix-34088`](testing/app-suffix-34088/) | A safe cleanup for macOS software names ending in ".app" |
| [`bitlocker-pin-42318`](testing/bitlocker-pin-42318/) | An enforced BitLocker startup PIN for non-admin Windows users |
| [`conditional-access-54654`](testing/conditional-access-54654/) | The PingFederate and Duo conditional access guides |
| [`fleetd-healthcheck-59727`](testing/fleetd-healthcheck-59727/) | fleetd health check scripts on Windows, Linux and macOS |
| [`google-ca-55107`](testing/google-ca-55107/) | The Google conditional access guide for iPhones |
| [`intune-entra-ids-44916`](testing/intune-entra-ids-44916/) | Reporting Intune and Entra device IDs from Windows hosts |
| [`linux-luks-54871`](testing/linux-luks-54871/) | The Linux disk encryption guides |
| [`mac-readiness`](testing/mac-readiness/) | Reports that check each Mac and its network before managed deployment |
| [`macos-temp-admin`](testing/macos-temp-admin/) | Time-limited admin rights on macOS |
| [`package-filename-identity`](testing/package-filename-identity/) | How Fleet decides a package is a new version: filename or contents |
| [`power-nap-46924`](testing/power-nap-46924/) | Installs and scripts on a sleeping Mac laptop |
| [`ppkg-wipe-55003`](testing/ppkg-wipe-55003/) | Resetting a Windows host set up with a provisioning package |
| [`servicenow-itam-38864`](testing/servicenow-itam-38864/) | Host and software fields for a ServiceNow ITAM export |

Each project's `README.md` opens with its status.


## Keeping the GitOps skill current

The `fleet-gitops` skill teaches agents Fleet's YAML rules. It comes from the template `fleetctl new` writes, so it
changes whenever Fleet's GitOps does.

- [`skill-sync-check.yml`](.github/workflows/skill-sync-check.yml) compares it with Fleet `main` every Monday and opens an
  issue when it falls behind.
- [`sync-fleet-gitops-skill.sh`](.github/scripts/sync-fleet-gitops-skill.sh) updates it. Run it on a branch and open a
  pull request. The only local change is a shorter description, which saves tokens in every Claude Code session.

Check the repo with the skill's validator before opening a pull request:

```bash
python3 .agents/skills/fleet-gitops/scripts/validate.py .
```


## Rules

This repository is public. Anyone can read what is committed here.

- Secrets live in GitHub repository secrets and appear as `$FLEET_*` variables. Nothing secret is committed.
- No customer or person names. Refer to a customer by its GitHub label, for example `customer-ufa`. Internal notes and
  links go in `testing/<project>/private/`, which git ignores.
- PR titles, PR descriptions and commit messages don't cite fleetdm/fleet issues. Each mention adds a permanent link on
  the upstream issue. Files in the repo can cite them.
- Work on a branch and merge through a pull request.
- Writing follows Fleet's writing guide. The short version is in [`CLAUDE.md`](CLAUDE.md).

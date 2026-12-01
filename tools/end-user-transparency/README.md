# End User Transparency

A Mac app and CLI that show the person using a Mac everything Fleet checks and stores about it: reports, policies (including hidden ones), labels, and the device record.
Each report gets a plain-language explanation written on the Mac from a table guide. No AI, no network, no cost.
`DESIGN.md` explains the choices.

## Why it exists

People who distrust device management rarely know what is collected, so they assume the worst.
This app answers with the data their own Mac sent, not with a policy document.

- Simple mode gives one sentence per report, grouped by theme, with a personal data level and what the report cannot see.
- Detailed mode shows the evidence: SQL, latest result, changes between runs, and the raw payload.
- Each report shows its description from the organization's GitOps repository, with a link to the source.
- The app checks that the SQL running on the Mac is the SQL published in that repository. A mismatch is shown, not hidden.

## Four tabs

| Tab | What it shows | Where it comes from | How it is checked |
| --- | --- | --- | --- |
| Reports | Scheduled reports, results, payload sent to Fleet | fleetd's local logs and live schedule | Live SQL compared with the published SQL |
| Policies | Every policy that applies, shown and hidden, with Fleet's pass or fail | Fleet's device API (as Fleet Desktop uses), plus published GitOps for SQL and hidden policies | The published SQL is re-run on the Mac and the answer compared with Fleet's |
| Labels | Labels this Mac is in, with their SQL | Fleet's device API | The SQL is re-run on the Mac to confirm membership, and compared with the published SQL |
| Device record | What Fleet stores: identity, people, network, hardware, software with last-opened dates | Fleet's device API | Values shown as Fleet stores them |

Fleet sends policies and labels as distributed queries, which osquery does not log on the host. The device API does not include policy SQL or hidden policies. The importer fills both gaps from the published GitOps: it follows each fleet file's `path:` references, so it knows which fleet and labels each policy targets, and it rebuilds patch policy SQL from Fleet-maintained app metadata.
On the test Mac this found 22 hidden policies, the same count Fleet reports in the host's `hidden_policies_count`.

## Where the data comes from

| Data | Source |
| --- | --- |
| Live schedule: SQL, interval, run count | `osquery_schedule`, read through the running osqueryd's extension socket |
| Results and the payload sent to Fleet | `/opt/orbit/osquery_log/osqueryd.snapshots.log` and `osqueryd.results.log`. fleetd starts osquery with `--logger_plugin=tls,filesystem`, so every result sent to Fleet is also written here |
| Explanations | `knowledge.json`: 74 osquery tables, each with what it reads, why an org collects it, what it cannot see, and a personal data level |
| Policies, labels, device record | `GET /api/latest/fleet/device/<token>` on the Mac's own Fleet server, with the device token in `/opt/orbit/identifier`. Read-only, every 5 minutes |
| Published descriptions, policy SQL, SQL fingerprints | `published.json`, made by `import_gitops.py` from one or more Fleet GitOps folders |

fleetd's files are root-only. The app asks for an admin password once per launch and runs `eut collect` as root. It copies the logs every 30 seconds, fetches the device record every 5 minutes, re-runs policy and label SQL every hour or when the user clicks Check again, and exits when the app quits.

Not shown: live queries an admin runs on demand, and Fleet's built-in detail queries themselves (their results appear in the Device record tab).

## How the table guide was checked

Every entry in `knowledge.json` was compared with Fleet's merged osquery schema (`schema/osquery_fleet_schema.json` in fleetdm/fleet, commit `ce5bebf`).
Every table exists and runs on macOS. Table text only claims what the table's columns can return.
Column rules raise the level when a report selects command lines, user names, web addresses, Wi-Fi names, project paths, or environment variables.

## CLI

The app binary is also the CLI. `build.sh` links it as `~/.local/bin/eut`.

```bash
eut summary
```

```bash
eut reports --json
```

```bash
eut report "listening ports"
```

```bash
eut policies
```

```bash
eut labels
```

```bash
eut device --json
```

```bash
eut coverage
```

Without root, `eut` reads the copy the app keeps. With `sudo`, it reads fleetd's logs directly.
JSON output carries `schema_version`. `eut coverage` exits 4 when a scheduled report's SQL differs from its published definition, so a script or agent can alert on it.

## Build

Needs Xcode command line tools for `swiftc`. The built app needs nothing else.

```bash
./build.sh
```

To refresh published definitions, point the importer at your GitOps folders and at fleetdm/fleet's `ee/maintained-apps/outputs` for patch policies (needs `yq`):

```bash
python3 import_gitops.py --fma ~/src/fleet/ee/maintained-apps/outputs ~/src/fleet/it-and-security ~/src/fleet.mpc.ad-gitops > published.json
```

Admins can ship their own `knowledge.json` or `published.json` to `/Library/Application Support/EndUserTransparency/`. The app prefers those over the built-in copies.

## Optional AI

Detailed mode shows "Ask Claude for a longer answer" only when the Claude Code CLI is installed. It runs only on click, with the user's own sign-in.

## Files

| File | Role |
| --- | --- |
| `Sources/Core.swift` | Finds and parses fleetd's data, explains reports, checks published SQL |
| `Sources/Device.swift` | Device API, hidden policy scoping, local policy and label checks, device record |
| `Sources/CLI.swift` | `eut` commands |
| `Sources/App.swift` | Native window with a WebKit page. No local server or open port |
| `index.html` | The page: simple and detailed modes |
| `knowledge.json` | Table guide |
| `published.json` | Published reports, policies, and labels |
| `import_gitops.py` | Builds `published.json` from GitOps folders |
| `build.sh` | Builds and ad hoc signs the app, links the CLI |

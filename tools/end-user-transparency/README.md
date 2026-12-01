# End User Transparency

A Mac app and CLI that show the person using a Mac every Fleet report that runs on it: what it looks at, how often, what it found, and the exact payload sent to Fleet.
Each report gets a plain-language explanation written on the Mac from a table guide. No AI, no network, no cost.
`DESIGN.md` explains the choices.

## Why it exists

People who distrust device management rarely know what is collected, so they assume the worst.
This app answers with the data their own Mac sent, not with a policy document.

- Simple mode gives one sentence per report, grouped by theme, with a personal data level and what the report cannot see.
- Detailed mode shows the evidence: SQL, latest result, changes between runs, and the raw payload.
- Each report shows its description from the organization's GitOps repository, with a link to the source.
- The app checks that the SQL running on the Mac is the SQL published in that repository. A mismatch is shown, not hidden.

## Where the data comes from

| Data | Source |
| --- | --- |
| Live schedule: SQL, interval, run count | `osquery_schedule`, read through the running osqueryd's extension socket |
| Results and the payload sent to Fleet | `/opt/orbit/osquery_log/osqueryd.snapshots.log` and `osqueryd.results.log`. fleetd starts osquery with `--logger_plugin=tls,filesystem`, so every result sent to Fleet is also written here |
| Explanations | `knowledge.json`: 74 osquery tables, each with what it reads, why an org collects it, what it cannot see, and a personal data level |
| Published descriptions and SQL fingerprints | `reports.json`, made by `import-gitops.sh` from one or more Fleet GitOps folders |

fleetd's files are root-only. The app asks for an admin password once per launch and runs `eut collect` as root, which copies them into a folder the user owns every 30 seconds and exits when the app quits.

Not shown: live queries and policy checks. osquery does not log distributed queries on the host.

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
eut coverage
```

Without root, `eut` reads the copy the app keeps. With `sudo`, it reads fleetd's logs directly.
JSON output carries `schema_version`. `eut coverage` exits 4 when a scheduled report's SQL differs from its published definition, so a script or agent can alert on it.

## Build

Needs Xcode command line tools for `swiftc`. The built app needs nothing else.

```bash
./build.sh
```

To refresh published descriptions, point the importer at your GitOps folders (needs `yq`):

```bash
./import-gitops.sh ~/src/fleet/it-and-security ~/src/fleet.mpc.ad-gitops > reports.json
```

Admins can ship their own `knowledge.json` or `reports.json` to `/Library/Application Support/EndUserTransparency/`. The app prefers those over the built-in copies.

## Optional AI

Detailed mode shows "Ask Claude for a longer answer" only when the Claude Code CLI is installed. It runs only on click, with the user's own sign-in.

## Files

| File | Role |
| --- | --- |
| `Sources/Core.swift` | Finds and parses fleetd's data, explains reports, checks published SQL |
| `Sources/CLI.swift` | `eut` commands |
| `Sources/App.swift` | Native window with a WebKit page. No local server or open port |
| `index.html` | The page: simple and detailed modes |
| `knowledge.json` | Table guide |
| `reports.json` | Published report definitions |
| `import-gitops.sh` | Builds `reports.json` from GitOps folders |
| `build.sh` | Builds and ad hoc signs the app, links the CLI |

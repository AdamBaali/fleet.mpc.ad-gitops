# Design

## Who it is for

| Person | Needs | Gets |
| --- | --- | --- |
| Employee who distrusts device management | A short, honest answer to "what does my company see?" | Simple mode: one sentence per report, grouped by theme, with a personal data level |
| Curious or technical employee | Proof, not a description | Detailed mode: SQL, schedule, latest result, changes between runs, the exact payload |
| IT or security admin | Find sensitive reports before employees do. Own the wording | The table guide is a JSON file they can review and edit |
| AI agent or script | Stable, machine-readable answers | `eut` CLI with `--json` output |

## Decisions

### Local explanations first, AI optional

Each report is explained by a local engine, not a language model.
The engine finds the osquery tables in the report's SQL and looks each one up in `knowledge.json`, a guide that says in plain words what the table reads, why an org collects it, what it cannot see, and how personal it is.
Columns raise the personal data level when they hold things like command lines, user names, or network names.
When a report has no SQL (it no longer runs), the engine uses its result columns.

Why:
- No cost, no network, no sign-in. It works on a basic Mac with nothing else installed.
- The same report gets the same explanation every time. An AI answer that changes on each click undermines trust.
- Admins can review and correct every sentence employees read.

AI stays as an opt-in "Ask Claude" button for a longer answer. It appears only when the Claude Code CLI is installed.

### One Swift binary, no Python

Macs without Xcode tools have no working `python3`. The first call shows an install prompt.
A single compiled binary has no runtime to install. The app and the CLI are the same binary, so they share one data loader and one explainer.

### Simple first, detail on demand

Simple mode is the default: themes, one sentence per report, a personal data level, and what the report cannot see.
Detailed mode adds the evidence. The choice is saved.

### Read-only, root only for copying

fleetd's logs are root-only. A collector copies them into a folder the user owns, then the rest runs as the user.
The app asks for an admin password once per launch. The CLI reads the logs directly under `sudo`, or reads the app's copy.

## CLI

```
eut reports [--json]            List reports: theme, schedule, rows, personal data level
eut report <name> [--json]      One report with its explanation and latest result
eut summary [--json]            Totals and themes for the whole Mac
eut collect [--loop ...]        Copy fleetd's logs (run as root)
```

`<name>` matches the full name, the title, or a unique part of either.
JSON output has a `schema_version` field. Exit code 2 means no data was found.

### Check what Fleet says, do not only repeat it

Policies and labels reach the Mac as distributed queries, which leave no local log. The app reads Fleet's answers from the device API and then asks the same question on the Mac with the published SQL.
Agreement shows the published SQL is what Fleet runs. Disagreement is shown, not hidden.
Hidden policies are found from the published GitOps scoping (fleet, platform, labels), and the count is compared with Fleet's own hidden policy count.

## Not in scope

- Live queries an admin runs on demand. They leave no trace on the host.
- Changing what Fleet collects. The app only reads.

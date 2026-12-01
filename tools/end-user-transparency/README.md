# End User Transparency

A small Mac app that shows the person using a Mac every Fleet report that runs on it.
For each report it shows the schedule, the SQL, the latest result, the rows that changed since the run before, and the exact payload sent to Fleet.
Claude writes a plain-language explanation of each report on request.

## Why it exists

People who distrust device management rarely know what is collected, so they assume the worst.
This app answers with the data their own Mac sent, not with a policy document.

- Every claim links to the SQL and the payload, so the user can check it without trusting IT.
- Each explanation says what the report cannot see, which answers fears with specifics.
- Each explanation names the likely purpose, so collection reads as security or support work.
- Each explanation rates the personal data level, so admins find sensitive reports before users do.

## Where the data comes from

| Data | Source |
| --- | --- |
| Live schedule: SQL, interval, run count | `osquery_schedule`, read through the running osqueryd's extension socket (`osqueryd -S --connect /opt/orbit/orbit-osquery.em`) |
| Results and the payload sent to Fleet | `/opt/orbit/osquery_log/osqueryd.snapshots.log` and `osqueryd.results.log`. fleetd starts osquery with `--logger_plugin=tls,filesystem`, so every result sent to Fleet is also written here |

Both sources are readable by root only.
`collector.sh` runs as root after one admin prompt, copies them every 30 seconds into `~/Library/Application Support/EndUserTransparency/data`, and exits when the app quits.
Everything else runs as the user, so the Claude call uses the user's own sign-in.

Not shown: live queries and policy checks. Fleet sends those as distributed queries, and osquery does not log them on the host.

## Build and run

Needs Xcode command line tools (`swiftc`), the `python3` that ships with macOS, and the Claude Code CLI signed in (`claude`, then `/login`) for explanations.

```bash
./build.sh
```

```bash
open "$HOME/Applications/End User Transparency.app"
```

To run without the app window, for testing:

```bash
python3 server.py --open
```

## Files

| File | Role |
| --- | --- |
| `main.swift` | Native window. Starts `server.py` and shows its page |
| `server.py` | Local web server on 127.0.0.1. Parses the logs and calls `claude -p` for explanations, cached per report |
| `index.html` | The page |
| `collector.sh` | Root copy loop |
| `build.sh` | Builds and ad hoc signs the `.app` |

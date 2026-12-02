# Handoff: package-filename-identity

## State
The API runs (T-0 to T-6) and the GitOps runs (G-1 to G-4) are done (2026-12-02, Fleet 4.95.0). Results are in
RESULTS.md and EVIDENCE.md. They match the code reading. The lab fleet is back to its base script package. The
feature request draft is ready to file.

## Next steps
1. File `drafts/feature-request.md` on fleetdm/fleet and reply on the confidential issue with the link.
2. Confirm the customer's package type (.sh, .py, .ps1, .zip or .tar.gz) and add it to the request.
3. Optional: a UI screenshot of T-3 (Software, `package-identity-probe`, "Add package", a renamed v2 file).

## Running services (keep them on)
None.

## Teardown
- Done: the reset pull request removed every test title. The fleet holds only `package-identity-probe.sh`.
- The GitOps inputs are no longer on `main`. To run G-1 to G-4 again, restore them from commit `1f3bbe8`
  (probe-tool 1.0 and 1.1) and commit `44935bc` (1.2 and its copy). The package YAML URLs pin those commits.
- When the request is closed, delete `fleets/package-identity-lab.yml` and the base package, then apply.

## Rules learned
- Pin raw GitHub URLs to a commit SHA. A dry run before the merge fetches the `main` URL and can cache a 404.
- `fleetctl gitops --dry-run` doesn't run the duplicate hash check. Only the live apply shows what the server does.
- Use `--form-string` for every form value but the file, so a value that starts with `@` is never read as a path.
- Keep errexit off while `ev_cmd` runs. A failing command under `set -e` ends the run before `ev_cmd` records the exit code.
- Never single-quote `$FLEET_API_TOKEN` inside an `ev_cmd` string. Call a helper script that reads `private/fleet.env`.
- The local token can expire while the GitHub secret keeps working. Check with `fleet-api.sh version` before a run.

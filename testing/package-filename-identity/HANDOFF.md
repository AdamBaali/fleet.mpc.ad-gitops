# Handoff: package-filename-identity

## State
The lab run is done (2026-12-02, Fleet 4.95.0). Results are in RESULTS.md and EVIDENCE.md. They match the code
reading. The feature request draft has the lab table.

## Next steps
1. Take a UI screenshot of T-3 (Software, `package-identity-probe`, "Add package", choose a renamed v2 file) for the
   feature request.
2. Confirm the customer's package type (.sh, .py, .ps1, .zip or .tar.gz).
3. File `drafts/feature-request.md` on fleetdm/fleet and reply on the confidential issue with the link.

## Running services (keep them on)
None.

## Teardown
- The run left a second package on `package-identity-probe` (T-4) and a `probe-tool.tar.gz` title (T-5) in the
  Package Identity Lab fleet. The next GitOps apply removes both, because they aren't in
  `fleets/package-identity-lab.yml`.
- When the request is closed, delete `fleets/package-identity-lab.yml` and the base package, then apply.

## Rules learned
- Use `--form-string` for every form value but the file, so a value that starts with `@` is never read as a path.
- Keep errexit off while `ev_cmd` runs. A failing command under `set -e` ends the run before `ev_cmd` records the exit code.
- Never single-quote `$FLEET_API_TOKEN` inside an `ev_cmd` string. Call a helper script that reads `private/fleet.env`.
- The local token can expire while the GitHub secret keeps working. Check with `fleet-api.sh version` before a run.

# G-3: GitOps: upgrade by a new versioned URL

- **Started:** 2026-12-02T13:23:16Z
- **Objective:** Change the package YAML from probe-tool 1.0 and 1.1 to probe-tool-1.2.tar.gz only, as a routine upgrade does
- **Expected:** Asked for: the same title with the new package. Code read: old titles deleted, a new title made

## Steps and evidence
- `01-apply-log.txt`: `gh run view 46890628099 --repo AdamBaali/fleet.mpc.ad-gitops --log | grep "Package Identity Lab\|probe-tool\|r`
- `02-titles-after.txt`: `scripts/titles.sh 20`

## Result: FAIL

Apply succeeded with no warning. Titles probe-tool-1.0.tar.gz (5523) and probe-tool-1.1.tar.gz (5524) were deleted, and 1.2 became a new title (5525). A routine upgrade by URL replaces the title instead of adding a version.

_Finished 2026-12-02T13:23:28Z_

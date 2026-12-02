# G-2: GitOps: tar.gz versions with versioned filenames

- **Started:** 2026-12-02T13:19:37Z
- **Objective:** Apply probe-tool-1.0.tar.gz and probe-tool-1.1.tar.gz from one multi-version package YAML
- **Expected:** Asked for: one title with two packages. Code read: two titles

## Steps and evidence
- `01-titles-after.txt`: `scripts/titles.sh 20`

## Result: FAIL

Apply succeeded with no warning. The multi-version package YAML made two titles, probe-tool-1.0.tar.gz (5523) and probe-tool-1.1.tar.gz (5524), not one title with two packages.

_Finished 2026-12-02T13:19:56Z_

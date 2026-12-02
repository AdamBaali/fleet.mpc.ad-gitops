# G-4: GitOps: identical package under two filenames

- **Started:** 2026-12-02T13:26:02Z
- **Objective:** List probe-tool-1.2.tar.gz and probe-tool-1.2-test.tar.gz (same SHA-256) in one package YAML
- **Expected:** Asked for: Fleet sees one package. Code read: two titles with the same bytes

## Steps and evidence
- `01-apply-log.txt`: `gh run view 46891155527 --repo AdamBaali/fleet.mpc.ad-gitops --log | grep "Package Identity Lab\|probe-tool\|r`
- `02-titles-after.txt`: `scripts/titles.sh 20`

## Result: FAIL

Apply succeeded with no warning. The same bytes became two titles, probe-tool-1.2.tar.gz (5525) and probe-tool-1.2-test.tar.gz (5526). The UI rejects the same case (T-2), with the title message.

_Finished 2026-12-02T13:26:18Z_

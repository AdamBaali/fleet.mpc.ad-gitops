# G-1: GitOps: script v2 under a new filename

- **Started:** 2026-12-02T13:19:37Z
- **Objective:** Apply package-identity-probe.sh and package-identity-probe-v2.sh in one fleet
- **Expected:** Asked for: both on one title. Code read: two titles

## Steps and evidence
- `01-apply-log.txt`: `gh run view 46890023705 --repo AdamBaali/fleet.mpc.ad-gitops --log | grep "Package Identity Lab\|software pack`
- `02-titles-after.txt`: `scripts/titles.sh 20`

The apply also removed the second package that API test T-4 added to package-identity-probe, because it is not in the YAML.

## Result: FAIL

Apply succeeded with no warning. v2 became its own title, package-identity-probe-v2 (id 5522), next to package-identity-probe (id 5516).

_Finished 2026-12-02T13:19:56Z_

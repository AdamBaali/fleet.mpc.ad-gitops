# T-5: tar.gz base title

- **Started:** 2026-12-02T13:01:39Z
- **Objective:** Add a .tar.gz package as a new title, the base for T-6
- **Expected:** 200, a new title named probe-tool.tar.gz

## Steps and evidence
- `01-upload.txt`: `'testing/package-filename-identity/scripts/upload.sh' '`

Title id for the .tar.gz: 5521
- `02-title-after.txt`: `'testing/package-filename-identity/scripts/title.sh' 55`

## Result: PASS

200. New title probe-tool.tar.gz (source tgz_packages), the whole filename as its name.

_Finished 2026-12-02T13:01:49Z_

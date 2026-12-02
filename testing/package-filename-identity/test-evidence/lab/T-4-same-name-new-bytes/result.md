# T-4: Same name, new bytes

- **Started:** 2026-12-02T13:01:38Z
- **Objective:** Control: a new version with the base filename
- **Expected:** 200, a second package on the title

## Steps and evidence
- `01-upload.txt`: `'testing/package-filename-identity/scripts/upload.sh' '`
- `02-title-after.txt`: `'testing/package-filename-identity/scripts/title.sh' 55`

## Result: PASS

200. The title now lists two packages with the same filename and different SHA-256.

_Finished 2026-12-02T13:01:49Z_

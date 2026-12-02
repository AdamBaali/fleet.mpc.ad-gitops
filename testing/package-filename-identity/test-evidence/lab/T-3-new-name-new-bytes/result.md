# T-3: New name, new bytes

- **Started:** 2026-12-02T13:01:37Z
- **Objective:** The feature request: a new version under a new filename, added to the chosen title
- **Expected:** Today (code read): 400 title mismatch. Asked for: 200, a second package on the title

## Steps and evidence
- `01-upload.txt`: `'testing/package-filename-identity/scripts/upload.sh' '`
- `02-title-after.txt`: `'testing/package-filename-identity/scripts/title.sh' 55`

## Result: FAIL

New bytes under a new name got 400 title mismatch. The title kept one package. This is the behaviour the feature request asks to change.

_Finished 2026-12-02T13:01:49Z_

# T-6: tar.gz new name, new bytes

- **Started:** 2026-12-02T13:01:40Z
- **Objective:** The feature request on .tar.gz, a likely format for a Linux fleet
- **Expected:** Today (code read): 400 title mismatch. Asked for: 200

## Steps and evidence
- `01-upload.txt`: `'testing/package-filename-identity/scripts/upload.sh' '`
- `02-title-after.txt`: `'testing/package-filename-identity/scripts/title.sh' 55`

## Result: FAIL

New bytes under a new name got 400 title mismatch on the .tar.gz title. Same behaviour as scripts.

_Finished 2026-12-02T13:01:49Z_

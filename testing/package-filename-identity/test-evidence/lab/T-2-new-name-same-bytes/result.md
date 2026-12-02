# T-2: New name, same bytes

- **Started:** 2026-12-02T13:01:36Z
- **Objective:** The customer's case: the base file renamed with -test, bytes unchanged
- **Expected:** Today (code read): 400 title mismatch. Asked for: the hash conflict message, since the bytes are already there

## Steps and evidence
- `01-upload.txt`: `'testing/package-filename-identity/scripts/upload.sh' '`
- `02-title-after.txt`: `'testing/package-filename-identity/scripts/title.sh' 55`

## Result: FAIL

Identical bytes under a new name got 400 'doesn't match the software title', not the hash conflict message. This is the misleading message in the request.

_Finished 2026-12-02T13:01:49Z_

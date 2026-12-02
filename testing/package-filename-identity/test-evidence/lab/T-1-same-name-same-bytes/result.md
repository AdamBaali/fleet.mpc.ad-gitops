# T-1: Same name, same bytes

- **Started:** 2026-12-02T13:01:36Z
- **Objective:** Control: re-add the exact base file to its title
- **Expected:** 409, the hash conflict message

## Steps and evidence
- `01-upload.txt`: `'testing/package-filename-identity/scripts/upload.sh' '`
- `02-title-after.txt`: `'testing/package-filename-identity/scripts/title.sh' 55`

## Result: PASS

409 with the hash conflict message. Title still has one package.

_Finished 2026-12-02T13:01:49Z_

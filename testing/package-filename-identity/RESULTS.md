# Results: package-filename-identity

Lab Fleet 4.95.0, fleet Package Identity Lab (id 20), run on 2026-12-02. Base title `package-identity-probe`
(id 5516, `sh_packages`) holds `package-identity-probe.sh`, SHA-256 `d8beb533…b1b2`.
Every upload uses `software_title_id`, the same request as "Add package" on a title page.

| ID | Upload | Bytes | HTTP | Message | Packages on title after | Verdict |
|---|---|---|---|---|---|---|
| T-1 | `package-identity-probe.sh` | same as base | 409 | already added (same SHA-256 hash) | 1 | PASS |
| T-2 | `package-identity-probe-test.sh` | same as base | 400 | doesn't match the software title | 1 | FAIL |
| T-3 | `package-identity-probe-v2.sh` | new | 400 | doesn't match the software title | 1 | FAIL |
| T-4 | `package-identity-probe.sh` | new | 200 | none | 2 | PASS |
| T-5 | `probe-tool.tar.gz` as a new title | new | 200 | none | 1 (title `probe-tool.tar.gz`) | PASS |
| T-6 | `probe-tool-test.tar.gz` to the T-5 title | new | 400 | doesn't match the software title | 1 | FAIL |

FAIL means the result differs from what the customer asks for. Every result matches the code reading in NOTES.md.

## T-2: new name, same bytes (2026-12-02): FAIL
- **Steps:** Upload the base file, renamed with `-test`, to title 5516.
- **Expected (asked for):** the hash conflict message, because the bytes are already on the title.
- **Actual:** 400 "Couldn't add. package-identity-probe-test.sh doesn't match the software title. To add it, go to Software and add it as new software."
- **Evidence:** `test-evidence/lab/T-2-new-name-same-bytes/`
- **Finding:** Fleet runs the title check before the duplicate hash check, so the message names the wrong cause.

## T-3: new name, new bytes (2026-12-02): FAIL
- **Steps:** Upload a v2 script named `package-identity-probe-v2.sh` to title 5516.
- **Expected (asked for):** 200 and a second package on the title.
- **Actual:** 400 title mismatch. The title kept one package.
- **Evidence:** `test-evidence/lab/T-3-new-name-new-bytes/`
- **Finding:** For script packages the filename is the title's identity. The title the admin picked doesn't override it.

## T-4: same name, new bytes (2026-12-02): PASS
- **Actual:** 200. Title 5516 lists two packages, both `package-identity-probe.sh`, with different SHA-256.
- **Finding:** The same new bytes are accepted when only the filename matches. The filename alone decides T-3.

## T-6: .tar.gz new name, new bytes (2026-12-02): FAIL
- **Steps:** Upload `probe-tool-test.tar.gz` to the `probe-tool.tar.gz` title (id 5521) with install and uninstall scripts.
- **Actual:** 400 title mismatch. The title kept one package.
- **Finding:** .tar.gz behaves like scripts. Its title keeps the full filename, extension included (T-5).

## T-1 and T-5: controls (2026-12-02): PASS
- T-1 shows the hash message the customer expected in T-2. T-5 created the .tar.gz base title for T-6.

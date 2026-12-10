See README.md for how this repository is organized, and testing/_framework/README.md for the testing method.

Keep sessions cheap:
- For a project's state, read its README.md status line and EVIDENCE.md. Open `test-evidence/` files only to check a claim.
- Use the helpers in `testing/_framework/` (fleet-api.sh, build-fleetd.sh, ev.sh) before writing a new script.
- Prefer the local Fleet (`local/fleet-local.sh`) and Docker or Lima hosts over the lab Fleet and QEMU VMs.

Fleet MCP: pick the server yourself, never ask which. Match the Fleet the work targets:
- `fleet-local` for the local Fleet (`https://localhost:8412`). Tests, reproductions and version checks run here.
  `fleet-local.sh up` starts it and sets up the server. Run it when `fleet-local` fails to connect.
- `fleet` for `https://fleet.mpc.ad`: changes merged to `main`, Home devices, and real MDM, ABM, VPP or Android.
- `$FLEET_URL`, in the shell or the project's `private/fleet.env`, decides when the task doesn't.
Name the server you used with each result.

Writing style for docs and comments: short, declarative sentences in the active voice. Sentence case headings. No em dashes.
No filler words (very, really, actually, basically, just, powerful, seamless). Say "hosts", not "endpoints" or "agents".
Comments explain why a choice was made, not what the code does. Never commit secrets.

This repository is public:
- No customer or person names in committed files. Use the customer's GitHub label. Internal links go in `testing/<project>/private/`, which git ignores.
- PR titles, PR descriptions, and commit messages never cite fleetdm/fleet issues (no `fleetdm/fleet#123`, no issue links). Files may.
- Work on a branch and merge through a pull request. A push to `main` applies to the lab Fleet.
- Verify before stating: read issues in full, check code at the customer's release tag, and test anything a customer will run.

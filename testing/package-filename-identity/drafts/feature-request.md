# Draft: feature request for fleetdm/fleet

Title: Keep a new package version on its software title when only the filename changes

Labels: `:product`, `customer-cisneros-l`

Fleet's feature request template asks a Fleetie filing for a customer for a Gong snippet, with the
"User requested this because / In the interim / Eventually" lines left as TODO for product design. The
paste-ready version in that shape, with the Gong link, is in `private/feature-request-final.md`. This file
keeps the full detail.

## Goal

| User story |
|---|
| As an IT admin, I want a new version of a script, .zip or .tar.gz package to stay on its existing software title when its filename changes, so that I can ship versioned files from vendors and build systems without renaming them, and keep one title per piece of software. |

## Context
- Requested by: customer-cisneros-l (manages software with GitOps)
- Tested on: Fleet 4.95.0. Same code at 4.96.0.

Fleet decides which title a package belongs to from the package's identity: bundle ID, upgrade code, or the name in
the package metadata. Script packages (.sh, .ps1, .py), .zip and .tar.gz have no metadata, so Fleet uses the
filename. A new version with a new filename is a different piece of software to Fleet.

Filenames often carry a version, a date or a checksum (`tool-1.2.tar.gz`, `tool-20261120.sh`). Today:

**GitOps (no error, no warning):**
- An upgrade that moves a package URL to the next versioned file deletes the old title and makes a new one.
- A multi-version package YAML ("multiple versions of the same software" in the GitOps docs) makes one title per
  file when the filenames differ.
- The same bytes under two filenames become two titles.

**UI and API ("Add package" on a title):**
- A new version with a new filename is rejected: "Couldn't add. tool-1.2.tar.gz doesn't match the software title.
  To add it, go to Software and add it as new software."
- A renamed copy with identical bytes gets the same title message, not "tool-test.sh package is already added (same
  SHA-256 hash)." The title check runs before the duplicate hash check.

.deb, .rpm, .pkg, .msi and .exe packages aren't affected. Their title comes from package metadata.

## Requirements
Minimum, even if the rest is out of scope (this is the customer's first ask):
- [ ] When Fleet rejects a package for a title, the message names the real cause: the name Fleet read from the
      package (the filename, for packages without metadata) doesn't match the title. For example: "Couldn't add.
      Fleet names this package "tool-1.2.tar.gz" from its filename, which doesn't match "tool-1.0.tar.gz"."

Full request:
- [ ] When an admin adds a package to a title (UI or API) and the package has no extracted identity, Fleet adds it
      to the chosen title whatever its filename.
- [ ] In GitOps, packages in one package YAML file belong to one title, whatever their filenames.
- [ ] In GitOps, a package YAML whose URL moves to a new file keeps its title (the package changes, the title stays).
- [ ] A package whose bundle ID or upgrade code belongs to a different title is still rejected.
- [ ] A package with the same SHA-256 as one already on the title gets the hash conflict message, whatever its filename.

## Steps to reproduce

GitOps:
1. In a fleet, add a package YAML with one entry: `url: https://example.com/tool-1.0.tar.gz` and install and
   uninstall scripts. Run GitOps. Fleet creates the title `tool-1.0.tar.gz`.
2. Change the URL to `tool-1.1.tar.gz`. Run GitOps. Fleet deletes `tool-1.0.tar.gz` and creates `tool-1.1.tar.gz`.
3. List both URLs in the same package YAML. Run GitOps. Fleet keeps two titles, not one title with two packages.

UI:
1. Add `probe.sh` as a custom package.
2. On the `probe` title, click "Add package" and choose `probe-v2.sh` with one line changed. Fleet rejects it with
   "doesn't match the software title".
3. Repeat with an unchanged copy named `probe-test.sh`. Fleet shows the same title message, not the hash message.

## Lab reproduction (Fleet 4.95.0, 2026-12-02)

| Path | Change | Result |
|---|---|---|
| GitOps | Add `probe-v2.sh` next to `probe.sh` | Two titles |
| GitOps | One package YAML, `tool-1.0.tar.gz` and `tool-1.1.tar.gz` | Two titles |
| GitOps | URL moves from 1.0/1.1 to `tool-1.2.tar.gz` | Old titles deleted, new title created |
| GitOps | One package YAML, `tool-1.2.tar.gz` and identical `tool-1.2-test.tar.gz` | Two titles, same SHA-256 |
| UI/API | Add package, same filename, same bytes | 409 "already added (same SHA-256 hash)" |
| UI/API | Add package, new filename, same bytes | 400 "doesn't match the software title" |
| UI/API | Add package, new filename, new bytes | 400 "doesn't match the software title" |
| UI/API | Add package, same filename, new bytes | 200, second package on the title |
| UI/API | Add package, new .tar.gz filename, new bytes | 400 "doesn't match the software title" |

Evidence: `testing/package-filename-identity/` in AdamBaali/fleet.mpc.ad-gitops.

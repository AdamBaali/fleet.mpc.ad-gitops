#!/bin/sh
# Version 2 of package-identity-probe.sh under a new filename, as a build system names a new release.
# Fleet names a script package's title after its filename, so this tests whether v2 joins the
# package-identity-probe title or becomes a title of its own. See testing/package-filename-identity/ (G-1).
set -eu
marker=/var/tmp/fleet-package-identity-probe
echo "package-identity-probe v2 installed $(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$marker"
cat "$marker"

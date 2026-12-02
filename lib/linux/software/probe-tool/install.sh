#!/bin/sh
# Unpacks probe-tool into /opt/probe-tool. Fleet sets INSTALLER_PATH to the downloaded .tar.gz.
set -eu
mkdir -p /opt
tar -xzf "$INSTALLER_PATH" -C /opt
cat /opt/probe-tool/VERSION

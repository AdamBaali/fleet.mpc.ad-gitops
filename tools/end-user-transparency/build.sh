#!/bin/sh
# Builds "End User Transparency.app" into ~/Applications.
set -eu
SRC="$(cd "$(dirname "$0")" && pwd)"
APP="${1:-$HOME/Applications/End User Transparency.app}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/EndUserTransparency" "$SRC/main.swift" -framework Cocoa -framework WebKit
cp "$SRC/server.py" "$SRC/index.html" "$SRC/collector.sh" "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>End User Transparency</string>
  <key>CFBundleIdentifier</key><string>local.end-user-transparency</string>
  <key>CFBundleExecutable</key><string>EndUserTransparency</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"

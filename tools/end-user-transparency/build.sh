#!/bin/sh
# Builds "End User Transparency.app" (app and CLI in one binary) into ~/Applications
# and links the CLI as ~/.local/bin/eut when that folder exists.
set -eu
SRC="$(cd "$(dirname "$0")" && pwd)"
APP="${1:-$HOME/Applications/End User Transparency.app}"
GEN="$(mktemp -d)"
trap 'rm -rf "$GEN"' EXIT

# Embed the table guide so the binary works with no other files next to it.
{
  printf 'let builtinKnowledgeJSON = ##"""\n'
  cat "$SRC/knowledge.json"
  printf '\n"""##\n'
  # Published reports, policies, and labels, made by import_gitops.py. Optional.
  printf 'let builtinPublishedJSON = ##"""\n'
  if [ -f "$SRC/published.json" ]; then cat "$SRC/published.json"; else printf '{}'; fi
  printf '\n"""##\n'
} > "$GEN/KnowledgeData.swift"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -o "$APP/Contents/MacOS/eut" "$SRC"/Sources/*.swift "$GEN/KnowledgeData.swift" -framework Cocoa -framework WebKit
cp "$SRC/index.html" "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>End User Transparency</string>
  <key>CFBundleIdentifier</key><string>local.end-user-transparency</string>
  <key>CFBundleExecutable</key><string>eut</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.2</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP" >/dev/null
echo "Built $APP"

if [ -d "$HOME/.local/bin" ]; then
  ln -sf "$APP/Contents/MacOS/eut" "$HOME/.local/bin/eut"
  echo "Linked CLI: $HOME/.local/bin/eut"
fi

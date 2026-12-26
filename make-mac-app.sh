#!/usr/bin/env bash
# Build the macOS .app bundle for the NBT CarPlay mac port.
# Usage: ./make-mac-app.sh [/path/to/NBT-CarPlay.app]   (default: /Applications/NBT-CarPlay.app)
# Rebuilds the release binary, assembles the bundle with icon/AppIcon.icns, and ad-hoc codesigns it.
set -euo pipefail
cd "$(dirname "$0")"

cargo build --release

APP="${1:-/Applications/NBT-CarPlay.app}"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp target/release/NBT-CarPlay "$APP/Contents/MacOS/NBT-CarPlay"
chmod +x "$APP/Contents/MacOS/NBT-CarPlay"
cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>NBT CarPlay</string>
  <key>CFBundleDisplayName</key><string>NBT CarPlay</string>
  <key>CFBundleIdentifier</key><string>com.lorafed.nbt-carplay</string>
  <key>CFBundleVersion</key><string>1.2.4</string>
  <key>CFBundleShortVersionString</key><string>1.2.4</string>
  <key>CFBundleExecutable</key><string>NBT-CarPlay</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSMinimumSystemVersion</key><string>11.0</string>
  <key>NSLocalNetworkUsageDescription</key><string>NBT CarPlay finds your BMW head unit on the ENET cable's local network.</string>
</dict>
</plist>
PLIST

# ad-hoc sign (xattr -cr first, or codesign refuses with "resource fork ... not allowed")
xattr -cr "$APP"
codesign --force --deep --sign - "$APP"
codesign --verify --strict "$APP"
echo "Built and signed: $APP"

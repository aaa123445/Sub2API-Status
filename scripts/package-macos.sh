#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Sub2API Status"
BUILD_DIR="$ROOT/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"

cd "$ROOT"
swift build -c release
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$ROOT/.build/release/Sub2APIStatus" "$APP_DIR/Contents/MacOS/Sub2APIStatus"
cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Sub2APIStatus</string>
<key>CFBundleIdentifier</key><string>app.sub2api.status</string>
<key>CFBundleName</key><string>Sub2API Status</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoads</key><false/></dict>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP_DIR"
cd "$BUILD_DIR"
ARCH="$(uname -m)"
ditto -c -k --sequesterRsrc --keepParent "$APP_NAME.app" "$APP_NAME-macos-$ARCH.zip"
echo "Created $BUILD_DIR/$APP_NAME-macos-$ARCH.zip"

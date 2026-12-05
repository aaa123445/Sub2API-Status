#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Sub2API Status"
VERSION="$(awk -F'"' '/static let currentVersion =/ { print $2; exit }' "$ROOT/Sources/Sub2APIStatus/GitHubUpdateChecker.swift")"
BUILD_NUMBER="2"
BUILD_DIR="$ROOT/build"
APP_DIR="$BUILD_DIR/$APP_NAME.app"
DMG_ROOT="$BUILD_DIR/dmg-root"
ICON_PATH="$BUILD_DIR/AppIcon.icns"

cd "$ROOT"
if [[ -z "$VERSION" ]]; then
    echo "Could not determine the app version from GitHubUpdateChecker.swift" >&2
    exit 1
fi
swift build -c release
swift "$ROOT/scripts/generate-app-icon.swift" "$ICON_PATH"
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$ROOT/.build/release/Sub2APIStatus" "$APP_DIR/Contents/MacOS/Sub2APIStatus"
cp "$ICON_PATH" "$APP_DIR/Contents/Resources/AppIcon.icns"
cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Sub2APIStatus</string>
<key>CFBundleIdentifier</key><string>app.sub2api.status</string>
<key>CFBundleName</key><string>Sub2API Status</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon.icns</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsArbitraryLoads</key><false/></dict>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP_DIR"
cd "$BUILD_DIR"
ARCH="$(uname -m)"
ZIP_PATH="$BUILD_DIR/$APP_NAME-v$VERSION-macos-$ARCH.zip"
DMG_PATH="$BUILD_DIR/$APP_NAME-v$VERSION-macos-$ARCH.dmg"
WORKFLOW_ZIP_PATH="$BUILD_DIR/$APP_NAME-macos-$ARCH.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP_NAME.app" "$ZIP_PATH"
cp "$ZIP_PATH" "$WORKFLOW_ZIP_PATH"

rm -rf "$DMG_ROOT"
mkdir -p "$DMG_ROOT"
ditto "$APP_DIR" "$DMG_ROOT/$APP_NAME.app"
ln -s /Applications "$DMG_ROOT/Applications"
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_ROOT" -ov -format UDZO "$DMG_PATH"
rm -rf "$DMG_ROOT"

echo "Created $ZIP_PATH"
echo "Created $DMG_PATH"
echo "Created $WORKFLOW_ZIP_PATH for the existing GitHub release workflow"

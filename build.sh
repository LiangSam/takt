#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="Takt"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

SOURCES=(
  "$ROOT_DIR/Sources/Localization.swift"
  "$ROOT_DIR/Sources/Models.swift"
  "$ROOT_DIR/Sources/HotkeyManager.swift"
  "$ROOT_DIR/Sources/TimeTrackerStore.swift"
  "$ROOT_DIR/Sources/PopoverView.swift"
  "$ROOT_DIR/Sources/AppDelegate.swift"
  "$ROOT_DIR/Sources/main.swift"
)

COMMON_FLAGS=(
  -O
  -swift-version 5
  -framework AppKit
  -framework SwiftUI
  -framework Carbon
  -framework CoreGraphics
  -framework ServiceManagement
)

rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

echo "Building $APP_NAME..."

ARM_BIN="$BUILD_DIR/${APP_NAME}_arm64"
X86_BIN="$BUILD_DIR/${APP_NAME}_x86_64"
FINAL_BIN="$MACOS_DIR/$APP_NAME"

swiftc "${SOURCES[@]}" "${COMMON_FLAGS[@]}" -target arm64-apple-macosx13.0 -o "$ARM_BIN"

if swiftc "${SOURCES[@]}" "${COMMON_FLAGS[@]}" -target x86_64-apple-macosx13.0 -o "$X86_BIN" 2>/dev/null; then
  lipo -create "$ARM_BIN" "$X86_BIN" -output "$FINAL_BIN"
  rm -f "$ARM_BIN" "$X86_BIN"
  echo "Built Universal Binary (arm64 + x86_64)."
else
  mv "$ARM_BIN" "$FINAL_BIN"
  echo "Built arm64 Binary."
fi

if [ -f "$ROOT_DIR/Assets/AppIcon.icns" ]; then
  cp "$ROOT_DIR/Assets/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleExecutable</key>
    <string>Takt</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.bob.takt</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Takt</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.1</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_BUNDLE" >/dev/null 2>&1 || true
ditto -c -k --keepParent "$APP_BUNDLE" "$BUILD_DIR/$APP_NAME.zip"

# Build drag-to-Applications DMG
DMG_STAGING="$BUILD_DIR/dmg_staging"
DMG_PATH="$BUILD_DIR/$APP_NAME.dmg"
rm -rf "$DMG_STAGING" "$DMG_PATH"
mkdir -p "$DMG_STAGING"
cp -R "$APP_BUNDLE" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"
if hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DMG_PATH" >/dev/null 2>&1; then
  rm -rf "$DMG_STAGING"
  DMG_SIZE=$(du -sh "$DMG_PATH" | awk '{print $1}')
  echo "Built DMG: $DMG_PATH ($DMG_SIZE)"
else
  rm -rf "$DMG_STAGING"
  echo "Warning: DMG creation skipped (hdiutil unavailable in current environment)."
fi

SIZE=$(du -sh "$APP_BUNDLE" | awk '{print $1}')
echo "Done: $APP_BUNDLE ($SIZE) & $BUILD_DIR/$APP_NAME.zip"

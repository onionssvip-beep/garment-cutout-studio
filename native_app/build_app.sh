#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SRC_DIR="$ROOT_DIR/native_app"
APP_NAME="白底精修台.app"
APP_DIR="$ROOT_DIR/$APP_NAME"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RES_DIR="$CONTENTS_DIR/Resources"

echo "[1/4] 准备应用包目录: $APP_DIR"
rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RES_DIR"

echo "[2/4] 生成应用图标 AppIcon.icns"
"$ROOT_DIR/runtime/python/bin/python3" "$SRC_DIR/make_icon.py" "$RES_DIR/AppIcon.icns"

echo "[3/4] 编译 SwiftUI 原生二进制 (arm64 macOS 14+)"
swiftc \
  -O \
  -target arm64-apple-macosx14.0 \
  -framework SwiftUI \
  -framework AppKit \
  -framework Network \
  -framework UniformTypeIdentifiers \
  -framework ImageIO \
  "$SRC_DIR/Models.swift" \
  "$SRC_DIR/FileHelpers.swift" \
  "$SRC_DIR/StudioAPIClient.swift" \
  "$SRC_DIR/StudioEngine.swift" \
  "$SRC_DIR/InspectorView.swift" \
  "$SRC_DIR/SingleWorkspaceView.swift" \
  "$SRC_DIR/BatchWorkspaceView.swift" \
  "$SRC_DIR/GarmentWhiteBGApp.swift" \
  -o "$MACOS_DIR/GarmentWhiteBGApp"

cat > "$CONTENTS_DIR/Info.plist" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>白底精修台</string>
    <key>CFBundleExecutable</key>
    <string>GarmentWhiteBGApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.garmentstudio.whitebg</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>白底精修台</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>2.0.0</string>
    <key>CFBundleVersion</key>
    <string>200</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
</dict>
</plist>
EOF

echo "[4/4] 本地签名应用包"
codesign --force --deep --sign - "$APP_DIR"

echo "BUILD_OK: $APP_DIR"

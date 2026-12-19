#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="GitSwitcher"
DISPLAY_NAME="Git 账号切换"
BUNDLE_ID="com.local.gitswitcher"

VERSION="${VERSION:-$(git describe --tags --match 'v*' --abbrev=0 2>/dev/null || true)}"
VERSION="${VERSION#v}"
VERSION="${VERSION:-0.0.0}"

ARCHS=(--arch arm64 --arch x86_64)

echo "▶ 编译 release 版本（arm64 + x86_64）…"
swift build -c release "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

APP="build/${APP_NAME}.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp Assets/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleName</key><string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key><string>${DISPLAY_NAME}</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

echo "▶ 本地签名（ad-hoc）…"
codesign --force --sign - "$APP"

# 用 ditto 压缩，保留代码签名和扩展属性；直接用 zip 命令可能破坏签名
ZIP="build/${APP_NAME}-${VERSION}-macOS.zip"
echo "▶ 压缩发布包…"
rm -f "$ZIP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$ZIP"

echo "✅ 完成：$APP"
echo "   运行：open \"$APP\""
echo "   安装：cp -R \"$APP\" /Applications/"
echo "   发布：$ZIP"

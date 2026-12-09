#!/bin/bash
# Собирает VisualMind.app и упаковывает его в DMG.
# Нужны только Command Line Tools (swift, codesign, hdiutil). Xcode не нужен.
#
#   ./scripts/build-dmg.sh            → build/VisualMind.dmg
#   VERSION=1.2 ./scripts/build-dmg.sh
set -euo pipefail
cd "$(dirname "$0")/.."

APP="VisualMind"
BUNDLE_ID="app.visualmind.notes"
VERSION="${VERSION:-1.0}"
BUILD_NUMBER="$(git rev-list --count HEAD 2>/dev/null || echo 1)"
OUT="build"
APP_DIR="$OUT/$APP.app"
DMG="$OUT/$APP.dmg"

echo "▸ Сборка (release)…"
swift build -c release 2>&1 | grep -v -e "could not determine XCTest paths" -e "xcrun: error" -e "^\s*$" || true
BIN="$(swift build -c release --show-bin-path 2>/dev/null)/$APP"
[ -x "$BIN" ] || { echo "✗ Сборка не удалась, бинарник не найден: $BIN"; exit 1; }

echo "▸ Упаковка $APP.app…"
rm -rf "$OUT"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BIN" "$APP_DIR/Contents/MacOS/$APP"
cp Packaging/AppIcon.icns "$APP_DIR/Contents/Resources/AppIcon.icns"

cat > "$APP_DIR/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>                <string>$APP</string>
    <key>CFBundleDisplayName</key>         <string>$APP</string>
    <key>CFBundleExecutable</key>          <string>$APP</string>
    <key>CFBundleIdentifier</key>          <string>$BUNDLE_ID</string>
    <key>CFBundleIconFile</key>            <string>AppIcon</string>
    <key>CFBundlePackageType</key>         <string>APPL</string>
    <key>CFBundleShortVersionString</key>  <string>$VERSION</string>
    <key>CFBundleVersion</key>             <string>$BUILD_NUMBER</string>
    <key>CFBundleDevelopmentRegion</key>   <string>ru</string>
    <key>LSMinimumSystemVersion</key>      <string>14.0</string>
    <key>LSApplicationCategoryType</key>   <string>public.app-category.productivity</string>
    <key>NSHighResolutionCapable</key>     <true/>
    <key>NSPrincipalClass</key>            <string>NSApplication</string>
</dict>
</plist>
PLIST

echo "▸ Подпись (ad-hoc)…"
codesign --force --deep --sign - "$APP_DIR"

echo "▸ Создание DMG…"
STAGE="$(mktemp -d)"
cp -R "$APP_DIR" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "$APP" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

echo "✓ Готово: $(pwd)/$DMG"

#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP="build/ShotBar.app"
export CLANG_MODULE_CACHE_PATH="${TMPDIR:-/tmp}/shotbar-mc"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
swiftc -O -target arm64-apple-macosx13.0 Sources/main.swift -o "$APP/Contents/MacOS/ShotBar"

cat > "$APP/Contents/Info.plist" <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>ShotBar</string>
    <key>CFBundleDisplayName</key><string>ShotBar</string>
    <key>CFBundleIdentifier</key><string>com.fth.shotbar</string>
    <key>CFBundleExecutable</key><string>ShotBar</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSDocumentsFolderUsageDescription</key><string>Ekran görüntülerini listelemek için Belgeler klasörüne erişim gerekiyor.</string>
    <key>NSDesktopFolderUsageDescription</key><string>Ekran görüntülerini listelemek için Masaüstü klasörüne erişim gerekiyor.</string>
</dict>
</plist>
EOF

codesign --force --sign - "$APP"
echo "Hazır: $APP"

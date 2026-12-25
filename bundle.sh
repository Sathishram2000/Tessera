#!/bin/sh
# Builds Tessara.app into ./build for Apple Silicon and Intel (no Xcode needed).
set -e
cd "$(dirname "$0")"
swift build -c release --triple arm64-apple-macosx14.0
swift build -c release --triple x86_64-apple-macosx14.0
APP=build/Tessara.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"
cp LICENSE THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/"
lipo -create -output "$APP/Contents/MacOS/Tessera" .build/arm64-apple-macosx/release/Tessera .build/x86_64-apple-macosx/release/Tessera
# The identifier stays app.tessera.mac: the Keychain item, vault and Accessibility permission belong to it.
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Tessara</string>
  <key>CFBundleDisplayName</key><string>Tessara</string>
  <key>CFBundleIdentifier</key><string>app.tessera.mac</string>
  <key>CFBundleExecutable</key><string>Tessera</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>2.2</string>
  <key>CFBundleVersion</key><string>4</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSCameraUsageDescription</key><string>Tessara reads the sync codes on your phone's screen. Pictures never leave this Mac.</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
# A stable identity keeps the Keychain from asking again after every rebuild (see Scripts/make-signing-identity.sh).
if security find-certificate -c "Tessera Local Signing" >/dev/null 2>&1; then
  codesign --force -s "Tessera Local Signing" "$APP"
else
  codesign --force -s - "$APP"
fi
echo "Built $APP"

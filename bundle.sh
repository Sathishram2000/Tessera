#!/bin/sh
# Builds Tessera.app into ./build (no Xcode needed).
set -e
cd "$(dirname "$0")"
swift build -c release
APP=build/Tessera.app
rm -rf "$APP" && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp .build/release/Tessera "$APP/Contents/MacOS/Tessera"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Tessera</string>
  <key>CFBundleIdentifier</key><string>app.tessera.mac</string>
  <key>CFBundleExecutable</key><string>Tessera</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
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

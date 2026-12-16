#!/bin/bash
# Builds Rolla and wraps it into build/Rolla.app
# Usage: ./scripts/build_app.sh
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Rolla.app"
CONTENTS="$APP/Contents"

echo "==> Compiling (release)"
swift build -c release
BIN_DIR="$(swift build -c release --show-bin-path)"

echo "==> Assembling $APP"
rm -rf "$APP" build/Rolla.iconset
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources/frames" "$CONTENTS/Resources/Sounds"
cp "$BIN_DIR/Rolla" "$CONTENTS/MacOS/Rolla"
cp Resources/frames/*.png "$CONTENTS/Resources/frames/"
# Bark sounds are optional; copy whatever exists.
find Resources/Sounds -maxdepth 1 -name 'bark*' \
    \( -name '*.m4a' -o -name '*.wav' -o -name '*.mp3' -o -name '*.aiff' \) \
    -exec cp {} "$CONTENTS/Resources/Sounds/" \;

cat > "$CONTENTS/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>               <string>Rolla</string>
    <key>CFBundleDisplayName</key>        <string>Rolla</string>
    <key>CFBundleIdentifier</key>         <string>com.harshit.rolla</string>
    <key>CFBundleExecutable</key>         <string>Rolla</string>
    <key>CFBundlePackageType</key>        <string>APPL</string>
    <key>CFBundleIconFile</key>           <string>Rolla</string>
    <key>CFBundleShortVersionString</key> <string>0.1.0</string>
    <key>CFBundleVersion</key>            <string>1</string>
    <key>LSMinimumSystemVersion</key>     <string>13.0</string>
    <key>LSUIElement</key>                <true/>
    <key>NSHighResolutionCapable</key>    <true/>
</dict>
</plist>
PLIST

echo "==> Making app icon"
swift scripts/make_iconset.swift Resources/frames/happy_0.png build/Rolla.iconset
iconutil -c icns build/Rolla.iconset -o "$CONTENTS/Resources/Rolla.icns"
rm -rf build/Rolla.iconset

echo "==> Signing (ad-hoc)"
codesign --force --deep -s - "$APP"

echo "==> Done: $APP"

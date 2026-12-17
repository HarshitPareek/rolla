#!/bin/bash
# Builds Rolla as a universal app (Apple Silicon + Intel) in build/Rolla.app
# Usage: ./scripts/build_app.sh             (everyday build, includes your bark files)
#        ./scripts/build_app.sh --release   (no bark files, plus build/Rolla-<version>.zip)
set -euo pipefail
cd "$(dirname "$0")/.."

VERSION="1.0"
RELEASE=0
[[ "${1:-}" == "--release" ]] && RELEASE=1

APP="build/Rolla.app"
CONTENTS="$APP/Contents"
ARCHS=(--arch arm64 --arch x86_64)

echo "==> Compiling (release, universal)"
swift build -c release "${ARCHS[@]}"
BIN_DIR="$(swift build -c release "${ARCHS[@]}" --show-bin-path)"

echo "==> Assembling $APP"
rm -rf "$APP" build/Rolla.iconset
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources/frames" "$CONTENTS/Resources/Sounds"
cp "$BIN_DIR/Rolla" "$CONTENTS/MacOS/Rolla"
cp Resources/frames/*.png "$CONTENTS/Resources/frames/"
# Bark sounds are optional; copy whatever exists (never into a public release).
[[ $RELEASE == 1 ]] || find Resources/Sounds -maxdepth 1 -name 'bark*' \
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
    <key>CFBundleShortVersionString</key> <string>VERSION_PLACEHOLDER</string>
    <key>CFBundleVersion</key>            <string>1</string>
    <key>LSMinimumSystemVersion</key>     <string>13.0</string>
    <key>LSUIElement</key>                <true/>
    <key>NSHighResolutionCapable</key>    <true/>
</dict>
</plist>
PLIST
sed -i '' "s/VERSION_PLACEHOLDER/$VERSION/" "$CONTENTS/Info.plist"

echo "==> Making app icon"
swift scripts/make_iconset.swift Resources/frames/happy_0.png build/Rolla.iconset
iconutil -c icns build/Rolla.iconset -o "$CONTENTS/Resources/Rolla.icns"
rm -rf build/Rolla.iconset

echo "==> Signing (ad-hoc)"
codesign --force --deep -s - "$APP"

echo "==> Done: $APP"

if [[ $RELEASE == 1 ]]; then
    ZIP="build/Rolla-$VERSION.zip"
    rm -f "$ZIP"
    # --norsrc --noextattr: leave out macOS file labels, which would show up as junk ._ files in the zip
    ditto -c -k --norsrc --noextattr --keepParent "$APP" "$ZIP"
    echo "==> Release zip: $ZIP"
fi

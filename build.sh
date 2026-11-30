#!/bin/zsh
# Builds TrueBlack.app in ./build. Pass --install to copy it to /Applications.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release

APP=build/TrueBlack.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/TrueBlack" "$APP/Contents/MacOS/TrueBlack"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

echo "Built $PWD/$APP"

if [[ "${1:-}" == "--install" ]]; then
  pkill -x TrueBlack 2>/dev/null || true
  rm -rf /Applications/TrueBlack.app
  cp -R "$APP" /Applications/
  echo "Installed to /Applications/TrueBlack.app"
fi

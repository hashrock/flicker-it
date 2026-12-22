#!/bin/bash
# build/flicker-it.app を作る。
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release --product FlickerApp
app=build/flicker-it.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/FlickerApp" "$app/Contents/MacOS/flicker-it"
cp scripts/Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
echo "$PWD/$app"

#!/bin/bash
# Builds "build/ZSA Helper.app", signed for this Mac only.
set -euo pipefail
cd "$(dirname "$0")/.."

app="build/ZSA Helper.app"
swift build -c release --product ZSAHelper
bin="$(swift build -c release --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin/ZSAHelper" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
codesign --force --sign - "$app"
echo "$app"

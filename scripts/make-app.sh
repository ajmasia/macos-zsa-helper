#!/bin/bash
# Builds "build/ZSA Helper.app", signed for this Mac only. Its arguments go to swift build.
set -euo pipefail
cd "$(dirname "$0")/.."

app="build/ZSA Helper.app"
swift build -c release --product ZSAHelper "$@"
bin="$(swift build -c release --show-bin-path "$@")"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin/ZSAHelper" "$app/Contents/MacOS/"
cp Resources/Info.plist "$app/Contents/"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
# Without a certificate, macOS would know the app by a hash that changes with each build, and refuse to open it at
# login once it is in another folder.
codesign --force --sign - --requirements '=designated => identifier "dev.ajmasia.macos-zsa-helper"' "$app"
echo "$app"

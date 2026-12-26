#!/bin/bash
# Draws Resources/AppIcon.icns and the logo of the README again. Only needed after changing the glyph or the app icon.
set -euo pipefail
cd "$(dirname "$0")/.."

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
swiftc -o "$work/app-icon" scripts/app-icon/main.swift Sources/ZSAHelperCore/Icon/KeyboardGlyph.swift
"$work/app-icon" "$work/AppIcon.iconset"
iconutil --convert icns --output Resources/AppIcon.icns "$work/AppIcon.iconset"
sips -s format png -Z 256 Resources/AppIcon.icns --out docs/images/logo.png >/dev/null
echo "Resources/AppIcon.icns and docs/images/logo.png"

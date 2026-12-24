#!/bin/bash
# Draws Resources/AppIcon.icns again. Only needed after changing the glyph or the app icon.
set -euo pipefail
cd "$(dirname "$0")/.."

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
swiftc -o "$work/app-icon" scripts/app-icon/main.swift Sources/ZSAHelperCore/Icon/KeyboardGlyph.swift
"$work/app-icon" "$work/AppIcon.iconset"
iconutil --convert icns --output Resources/AppIcon.icns "$work/AppIcon.iconset"
echo "Resources/AppIcon.icns"

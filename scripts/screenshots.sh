#!/bin/bash
# Draws the images of docs/images again, from a layout of the tests. Only needed after changing the overlay.
set -euo pipefail
cd "$(dirname "$0")/.."

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
# Built as a single module, which cannot import a part of itself.
grep -v "^import ZSAHelperCore" Sources/ZSAHelper/OverlayView.swift > "$work/OverlayView.swift"
find Sources/ZSAHelperCore -name "*.swift" -print0 |
    xargs -0 swiftc -swift-version 6 -lsqlite3 -o "$work/screenshots" \
        scripts/screenshots/main.swift "$work/OverlayView.swift"
"$work/screenshots" Tests/ZSAHelperCoreTests/Fixtures/oryx-graphql-aOa9o-m57ozV.json docs/images

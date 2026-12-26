#!/bin/bash
# Builds the app, puts it in /Applications in place of the one that was there, and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."

app="/Applications/ZSA Helper.app"
id="dev.ajmasia.zsa-helper"
if [ -e "$app" ] && [ "$(defaults read "$app/Contents/Info" CFBundleIdentifier 2>/dev/null)" != "$id" ]; then
    echo "$app is another app. Nothing has been installed." >&2
    exit 1
fi

scripts/make-app.sh
# Only one can follow the keyboard, wherever it was opened from.
if pkill -U "$(id -u)" -x ZSAHelper; then
    for _ in {1..50}; do
        pgrep -U "$(id -u)" -x ZSAHelper >/dev/null || break
        sleep 0.1
    done
    if pgrep -U "$(id -u)" -x ZSAHelper >/dev/null; then
        echo "ZSA Helper is still open. Quit it and run this again." >&2
        exit 1
    fi
fi
rm -rf "$app"
cp -R "build/ZSA Helper.app" "$app"
open "$app"
echo "Installed in $app"

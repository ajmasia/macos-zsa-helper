#!/bin/bash
# Builds the app, puts it in /Applications in place of the one that was there, and opens it.
set -euo pipefail
cd "$(dirname "$0")/.."

scripts/make-app.sh
ZSA_HELPER_BUILT="$PWD/build/ZSA Helper.app" scripts/zsa-helper
# Only one copy stays on the Mac: Spotlight would find both.
rm -rf "build/ZSA Helper.app"

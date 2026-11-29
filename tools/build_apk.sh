#!/usr/bin/env bash
# Builds a debug APK into build/ (git-ignored) for testing on a phone.
# Needs: Godot editor + matching Android export templates, and in Editor Settings
# the Android SDK path, Java SDK path and debug keystore (Godot fills these in once set from the editor).
# Usage: GODOT=/path/to/godot tools/build_apk.sh            (debug, default)
#        GODOT=/path/to/godot tools/build_apk.sh release    (needs a release keystore)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
MODE="${1:-debug}"
mkdir -p build
touch build/.gdignore          # keep Godot from importing build output
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-"$MODE" "Android" build/marbelt.apk
ls -lh build/marbelt.apk

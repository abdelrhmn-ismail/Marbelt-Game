#!/usr/bin/env bash
# Builds the signed release files:
#   build/marbelt-release.aab  -> upload to Google Play
#   build/marbelt-release.apk  -> install on your own phone (same signature as the store build)
#
#   GODOT=/path/to/Godot_v4.7.2-stable_linux.x86_64 tools/export_release.sh
#
# The key and its password live ONLY in this project's keys/ folder
# (ignored by git, excluded from the export). Back that folder up in 3 safe places.
# Before each new Play upload, raise version/code (and version/name) in export_presets.cfg.
set -euo pipefail
cd "$(dirname "$0")/.."

GODOT="${GODOT:-godot}"
KEYSTORE="keys/marbelt-release.keystore"
PASS_FILE="keys/marbelt-release.pass"
ALIAS="marbelt"

[ -f "$KEYSTORE" ] && [ -f "$PASS_FILE" ] || { echo "Missing $KEYSTORE or $PASS_FILE"; exit 1; }
command -v "$GODOT" >/dev/null 2>&1 || [ -x "$GODOT" ] || { echo "Godot not found: set GODOT=/path/to/godot"; exit 1; }

mkdir -p build
touch build/.gdignore
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$PWD/$KEYSTORE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$ALIAS"
GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat "$PASS_FILE")"
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD

"$GODOT" --headless --path . --install-android-build-template \
	--export-release "Android Release" build/marbelt-release.aab
"$GODOT" --headless --path . --export-release "Android" build/marbelt-release.apk

ls -la build/marbelt-release.aab build/marbelt-release.apk
echo "== Done: build/marbelt-release.aab (Google Play) + build/marbelt-release.apk (phone)"

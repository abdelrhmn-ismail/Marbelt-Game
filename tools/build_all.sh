#!/usr/bin/env bash
# Builds the 500-level pack using 8 parallel Godot processes, then merges.
# Usage: GODOT=/path/to/godot tools/build_all.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
rm -rf data/parts
RANGES="1:110 111:190 191:250 251:310 311:365 366:415 416:460 461:500"
for r in $RANGES; do
  "$GODOT" --headless --path . -s tools/build_levels.gd -- build "${r%%:*}" "${r##*:}" > "/tmp/marble_build_${r%%:*}.log" 2>&1 &
done
wait
"$GODOT" --headless --path . -s tools/build_levels.gd -- merge
rm -rf data/parts

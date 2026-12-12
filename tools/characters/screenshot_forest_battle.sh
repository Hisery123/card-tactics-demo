#!/usr/bin/env bash
# In-game screenshots of the forest characters fighting (software rendering).
# Usage: tools/characters/screenshot_forest_battle.sh <out_dir>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
out="$(realpath -m "${1:?output directory}")"; mkdir -p "$out"
# Fixed frame step so animations advance the same amount per rendered frame.
xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --resolution 1600x900 --fixed-fps 20 \
  --script res://tools/characters/screenshot_forest_battle.gd -- "$out" 2>&1 | grep "saved\|SCRIPT ERROR" || true

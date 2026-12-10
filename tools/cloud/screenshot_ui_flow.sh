#!/usr/bin/env bash
# Runs the UI smoke test with software rendering and saves screenshots of the
# main gameplay screens (world HUD, shop, waypoints, battle, result, pause).
# Usage: bash tools/cloud/screenshot_ui_flow.sh <output_dir>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
out="$(realpath -m "${1:?output directory}")"; mkdir -p "$out"
timeout 600 xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --resolution 1600x900 \
  --script res://tools/cloud/check_ui_flow.gd -- "$out" 2>&1 \
  | grep -v "ALSA\|audio\|init_output_device\|status < 0\|V-Sync\|set_use_vsync\|MOVE \|^$" || true
ls "$out"

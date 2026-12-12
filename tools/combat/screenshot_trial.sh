#!/usr/bin/env bash
# Software-rendered screenshots of the forest trial (Xvfb + Mesa llvmpipe).
# Usage: tools/combat/screenshot_trial.sh <out_dir>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
out="$(realpath -m "${1:-screenshots/forest_trial}")"
mkdir -p "$out"
xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --resolution 1600x900 \
  --script res://tools/combat/screenshot_trial.gd -- "$out" 2>&1 \
  | grep -v "ALSA\|audio\|init_output_device\|^$\|leaked at exit\|still in use\|PagedAllocator\|   at: " || true

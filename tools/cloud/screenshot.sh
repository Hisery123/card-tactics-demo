#!/usr/bin/env bash
# Software-rendered screenshot of a scene (Xvfb + Mesa llvmpipe, no GPU needed).
# Usage: bash tools/cloud/screenshot.sh res://scenes/ui/menu/main_menu.tscn out.png [frames=30]
# Requires xvfb-run and Mesa (apt: xvfb libgl1-mesa-dri). Slow; for spot checks only.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
scene="$1"; out="$(realpath -m "$2")"; frames="${3:-30}"
xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --resolution 1600x900 \
  --script res://tools/cloud/screenshot.gd -- "$scene" "$out" "$frames" 2>&1 \
  | grep -v "ALSA\|audio\|init_output_device\|^$" || true
[ -s "$out" ] && echo "saved $out"

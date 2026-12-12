#!/usr/bin/env bash
# Pose sheets of the forest characters (software rendering). Usage: forest_pose_sheet.sh <out_dir> [name ...]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
out="$(realpath -m "$1")"; shift
mkdir -p "$out"
xvfb-run -a -s "-screen 0 1800x1100x24" godot --rendering-driver opengl3 --resolution 1800x1100 \
  --script res://tools/characters/forest_pose_sheet.gd -- "$out" "$@" 2>&1 | grep "saved\|SCRIPT ERROR" || true

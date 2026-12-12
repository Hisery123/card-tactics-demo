#!/usr/bin/env bash
# Regenerates resources/combat/**.tres from data/combat/forest_v01.json.
set -euo pipefail
cd "$(dirname "$0")/../.."
godot --headless --path . --script res://tools/combat/build_combat_data.gd 2>&1 | grep -v "^Godot Engine\|^$" || true

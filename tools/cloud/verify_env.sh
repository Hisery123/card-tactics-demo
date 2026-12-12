#!/usr/bin/env bash
# End-to-end verification of the cloud toolchain against this repository.
# Usage: bash tools/cloud/verify_env.sh [--with-export]
# Exits non-zero if any step fails; prints a PASS/FAIL line per step.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
LOG_DIR="tmp_cloud_verify/logs"; mkdir -p "$LOG_DIR"
failed=0

step() { # name command...
  local name="$1"; shift
  if "$@" >"$LOG_DIR/$name.log" 2>&1; then echo "PASS  $name"
  else echo "FAIL  $name  (see $LOG_DIR/$name.log)"; failed=1; fi
}
run_scene() { # scene must run 120 frames with no engine/script errors
  local out; out="$(timeout 180 godot --headless --quit-after 120 "$1" 2>&1)" || { echo "$out"; return 1; }
  # Quitting while music plays makes the engine report the stream as "still in
  # use at exit"; that shutdown notice is not a game error.
  echo "$out"; ! grep -v "still in use at exit" <<<"$out" | grep -q "ERROR"
}

step tool_versions      bash -c 'godot --version && blender --version'
step godot_import       godot --headless --import
step main_scene_boot    run_scene res://scenes/ui/menu/main_menu.tscn
step core_scene_battle  run_scene res://scenes/battlefield_25d.tscn
step core_scene_world   run_scene res://scenes/world/world_vertical_slice.tscn
step blender_smoke_glb  blender --background --python tools/blender/smoke/generate_smoke_asset.py
step godot_import_glb   godot --headless --import
step smoke_asset_check  godot --headless --script res://tools/cloud/check_smoke_asset.gd
step ui_flow_check      godot --headless --script res://tools/cloud/check_ui_flow.gd
step character_anim    godot --headless --script res://tools/cloud/check_character_animation.gd
step vfx_regression     bash -c 'out="$(timeout 300 godot --headless --script res://tools/vfx_regression.gd 2>&1)"; echo "$out"; grep -q "VFX REGRESSION failures=0" <<<"$out"'
step project_load_check godot --headless --script res://tools/cloud/check_project.gd
step forest_characters   godot --headless --script res://tools/characters/check_forest_characters.gd
step trial_menu_boot    run_scene res://scenes/ui/menu/forest_trial_menu.tscn
step trial_battle_boot  run_scene res://scenes/combat/forest_trial_battle.tscn
step trial_flow_check   godot --headless --script res://tools/combat/check_trial_flow.gd
step combat_tests       bash tools/combat/run_combat_tests.sh
if [ "${1:-}" = "--with-export" ]; then
  step export_linux     bash tools/cloud/export_game.sh linux
  step export_windows   bash tools/cloud/export_game.sh windows
  step packed_scene_run bash -c 'cd /tmp && out="$(timeout 180 godot --headless --main-pack "$OLDPWD/build/linux/card_tactics.pck" --quit-after 120 2>&1)"; echo "$out"; ! grep -v "still in use at exit" <<<"$out" | grep -q ERROR'
fi
grep -h "^check_" "$LOG_DIR"/smoke_asset_check.log "$LOG_DIR"/ui_flow_check.log "$LOG_DIR"/project_load_check.log
grep -h "^CHARACTER ANIMATION" "$LOG_DIR"/character_anim.log
grep -h "^VFX REGRESSION" "$LOG_DIR"/vfx_regression.log 2>/dev/null
exit $failed

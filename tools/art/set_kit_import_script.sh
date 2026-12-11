#!/usr/bin/env bash
# Points the generated vertex-colour GLBs (environment kit and character gear)
# at tools/world/kit_post_import.gd. Run once after new GLBs were imported for
# the first time, then run `godot --headless --import` again.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
sed -i 's|^import_script/path=""|import_script/path="res://tools/world/kit_post_import.gd"|' \
  art/environments/kit/models/*/*.glb.import art/characters/gear/*.glb.import
grep -L "kit_post_import" art/environments/kit/models/*/*.glb.import art/characters/gear/*.glb.import || echo "all kit GLBs use the post-import script"

#!/usr/bin/env bash
# Headless export of the game using the presets in export_presets.cfg.
# Usage: bash tools/cloud/export_game.sh [linux|windows|all] [release|debug]
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
target="${1:-all}"; mode="${2:-release}"

export_one() { # preset output
  mkdir -p "$(dirname "$2")"
  touch build/.gdignore   # keep Godot from scanning build output as project files
  godot --headless "--export-$mode" "$1" "$2"
  [ -s "$2" ] || { echo "export failed: $2 not produced" >&2; exit 1; }
  ls -lh "$(dirname "$2")"
}

mkdir -p build
case "$target" in
  linux)   export_one "Linux" build/linux/card_tactics.x86_64 ;;
  windows) export_one "Windows Desktop" build/windows/card_tactics.exe ;;
  all)     export_one "Linux" build/linux/card_tactics.x86_64
           export_one "Windows Desktop" build/windows/card_tactics.exe ;;
  *) echo "unknown target: $target" >&2; exit 2 ;;
esac

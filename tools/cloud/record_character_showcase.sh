#!/usr/bin/env bash
# Records the character showcase (all units, all animation states) with
# software rendering and writes an MP4 and a GIF.
# Usage: bash tools/cloud/record_character_showcase.sh <output_dir>
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
out="$(realpath -m "${1:?output directory}")"; frames="$out/frames"; rm -rf "$frames"; mkdir -p "$frames"
fps=20; count=$((fps * 12))
timeout 1500 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --resolution 1280x720 \
  --write-movie "$frames/frame.png" --fixed-fps $fps --quit-after $count res://scenes/characters/character_showcase.tscn >/dev/null 2>&1 || true
ffmpeg -y -loglevel error -framerate $fps -i "$frames/frame%08d.png" -pix_fmt yuv420p -vf "scale=1280:720" "$out/character_showcase.mp4"
ffmpeg -y -loglevel error -framerate $fps -i "$frames/frame%08d.png" \
  -vf "fps=12,scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer" "$out/character_showcase.gif"
rm -rf "$frames"
ls -lh "$out"/character_showcase.*

#!/usr/bin/env bash
# Cloud/Linux development environment bootstrap for card-tactics-prototype.
#
# Installs (idempotently, no GUI required):
#   - Godot 4.7-stable headless-capable editor binary  -> `godot`
#   - Godot 4.7 export templates (Linux + Windows x86_64 only)
#   - Blender 5.2 as the official `bpy` Python module in a venv -> `blender`
#     (thin wrapper that accepts `blender --background --python x.py -- args`)
#
# Usage:  bash tools/cloud/setup_env.sh
# Env:    CLOUD_TOOLS_DIR  install root (default: ~/.local/share/card-tactics-tools)
#         CLOUD_BIN_DIR    where `godot` / `blender` launchers go
#         SKIP_EXPORT_TEMPLATES=1  skip the ~1 GB template download
set -euo pipefail

GODOT_VERSION="4.7"
GODOT_FLAVOR="stable"
GODOT_TAG="${GODOT_VERSION}-${GODOT_FLAVOR}"
GODOT_ZIP="Godot_v${GODOT_TAG}_linux.x86_64.zip"
GODOT_ZIP_SHA512="b639ca9c1ddea39bb3df89bd5283a51ca6047467abe6b25e9436566f2b2082ede633025073989ecf39c7d5d3c2493d80ea13e3af6dd5e261bbf89e462d6d2214"
GODOT_TPZ="Godot_v${GODOT_TAG}_export_templates.tpz"
GODOT_TPZ_SHA512="1035dfde4edcc2472bb0c0b9610ce3ee9302642c2b9957e9066372f9f6bb759ab250c8887551a66f0bc5f51bbd9a58bb45e33a0f29844e97615a9b1138c1120e"
GODOT_BASE_URL="https://github.com/godotengine/godot/releases/download/${GODOT_TAG}"
# Matches the "Khronos glTF Blender I/O v5.2.x" generator of the committed GLBs.
BPY_VERSION="5.2.5"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_DIR="${CLOUD_TOOLS_DIR:-$HOME/.local/share/card-tactics-tools}"
if [ -z "${CLOUD_BIN_DIR:-}" ]; then
  if [ -w /usr/local/bin ]; then CLOUD_BIN_DIR=/usr/local/bin; else CLOUD_BIN_DIR="$HOME/.local/bin"; fi
fi
mkdir -p "$TOOLS_DIR" "$CLOUD_BIN_DIR"

log() { echo "[setup_env] $*"; }

fetch() { # url dest sha512
  local url="$1" dest="$2" sha="$3"
  if [ -f "$dest" ] && echo "$sha  $dest" | sha512sum -c --status; then return 0; fi
  log "downloading $url"
  curl -fsSL --retry 4 --retry-delay 2 -o "$dest.part" "$url"
  echo "$sha  $dest.part" | sha512sum -c --status || { echo "checksum mismatch: $dest" >&2; exit 1; }
  mv "$dest.part" "$dest"
}

# ---------------------------------------------------------------- Godot editor
GODOT_BIN="$TOOLS_DIR/godot/Godot_v${GODOT_TAG}_linux.x86_64"
if [ ! -x "$GODOT_BIN" ]; then
  mkdir -p "$TOOLS_DIR/godot"
  fetch "$GODOT_BASE_URL/$GODOT_ZIP" "$TOOLS_DIR/godot/$GODOT_ZIP" "$GODOT_ZIP_SHA512"
  python3 -m zipfile -e "$TOOLS_DIR/godot/$GODOT_ZIP" "$TOOLS_DIR/godot/"
  chmod +x "$GODOT_BIN"
  rm -f "$TOOLS_DIR/godot/$GODOT_ZIP"
fi
ln -sf "$GODOT_BIN" "$CLOUD_BIN_DIR/godot"
log "godot: $("$GODOT_BIN" --version)"

# ------------------------------------------------------------ export templates
TEMPLATE_DIR="$HOME/.local/share/godot/export_templates/${GODOT_VERSION}.${GODOT_FLAVOR}"
if [ "${SKIP_EXPORT_TEMPLATES:-0}" != "1" ] && [ ! -f "$TEMPLATE_DIR/linux_release.x86_64" ]; then
  mkdir -p "$TEMPLATE_DIR"
  fetch "$GODOT_BASE_URL/$GODOT_TPZ" "$TOOLS_DIR/godot/$GODOT_TPZ" "$GODOT_TPZ_SHA512"
  python3 - "$TOOLS_DIR/godot/$GODOT_TPZ" "$TEMPLATE_DIR" <<'PY'
import sys, zipfile, os
wanted = {"version.txt", "linux_debug.x86_64", "linux_release.x86_64",
          "windows_debug_x86_64.exe", "windows_release_x86_64.exe",
          "windows_debug_x86_64_console.exe", "windows_release_x86_64_console.exe"}
with zipfile.ZipFile(sys.argv[1]) as z:
    for info in z.infolist():
        name = os.path.basename(info.filename)
        if name in wanted:
            with z.open(info) as src, open(os.path.join(sys.argv[2], name), "wb") as dst:
                while chunk := src.read(1 << 20):
                    dst.write(chunk)
PY
  chmod +x "$TEMPLATE_DIR"/linux_*.x86_64
  rm -f "$TOOLS_DIR/godot/$GODOT_TPZ"
fi
[ -d "$TEMPLATE_DIR" ] && log "export templates: $(ls "$TEMPLATE_DIR" | tr '\n' ' ')"

# ------------------------------------------------------- Blender (bpy module)
VENV="$TOOLS_DIR/blender-venv"
if ! "$VENV/bin/python" -c "import bpy,sys; sys.exit(0 if bpy.app.version_string.startswith('${BPY_VERSION}') else 1)" 2>/dev/null; then
  # bpy links against a few X11/GL client libraries even in background mode.
  if ! ldconfig -p | grep -q 'libXxf86vm.so.1' || ! ldconfig -p | grep -q 'libSM.so.6' \
     || ! ldconfig -p | grep -q 'libXi.so.6' || ! ldconfig -p | grep -q 'libxkbcommon.so.0' \
     || ! ldconfig -p | grep -q 'libGL.so.1'; then
    if command -v apt-get >/dev/null; then
      SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
      $SUDO apt-get update -qq || true
      DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq --no-install-recommends \
        libxxf86vm1 libxfixes3 libxi6 libxrender1 libxkbcommon0 libsm6 libice6 libgl1 libegl1 >/dev/null
    else
      log "WARNING: missing X11/GL client libs and no apt-get; install them manually"
    fi
  fi
  python3 -m venv "$VENV"
  "$VENV/bin/pip" install -q --upgrade pip
  "$VENV/bin/pip" install -q "bpy==${BPY_VERSION}"
fi
# Pillow is used by tools/art/generate_terrain_textures.py (numpy ships with bpy).
"$VENV/bin/python" -c "import PIL" 2>/dev/null || "$VENV/bin/pip" install -q pillow
# soundfile is used by tools/audio/generate_audio.py to write OGG Vorbis.
"$VENV/bin/python" -c "import soundfile" 2>/dev/null || "$VENV/bin/pip" install -q soundfile
cat > "$CLOUD_BIN_DIR/blender" <<EOF2
#!/usr/bin/env bash
exec "$VENV/bin/python" "$SCRIPT_DIR/blender_cli.py" "\$@"
EOF2
chmod +x "$CLOUD_BIN_DIR/blender"
log "blender: $("$CLOUD_BIN_DIR/blender" --version)"

# ------------------------------------- software rendering (screenshots, optional)
if ! command -v xvfb-run >/dev/null && command -v apt-get >/dev/null; then
  SUDO=""; [ "$(id -u)" -ne 0 ] && SUDO="sudo"
  $SUDO apt-get update -qq || true
  DEBIAN_FRONTEND=noninteractive $SUDO apt-get install -y -qq --no-install-recommends \
    xvfb libgl1-mesa-dri >/dev/null || log "WARNING: could not install xvfb/mesa; screenshots unavailable"
fi

case ":$PATH:" in *":$CLOUD_BIN_DIR:"*) ;; *) log "NOTE: add $CLOUD_BIN_DIR to PATH";; esac
log "done"

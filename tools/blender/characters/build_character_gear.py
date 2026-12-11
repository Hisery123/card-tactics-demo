"""Builds character gear (weapons, hats, cloaks) as small GLB attachments.

    blender --background --python tools/blender/characters/build_character_gear.py

Gear gives units that share a base model a distinct silhouette and role. Each
piece is authored with its grip / mount point at the origin, long axis up (+Z
here, +Y in Godot) and its front towards -Y, and is attached to a skeleton bone
by a CharacterLoadout resource. Output: art/characters/gear/<id>.glb.
Uses the same vertex-colour builder and materials as the environment kit.
"""

import math
import os
import sys

import bpy

sys.path.insert(0, os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "environment")))
import build_environment_kit as kit  # noqa: E402

OUT = os.path.join(kit.ROOT, "art", "characters", "gear")
GEAR = {}


def gear(gear_id, seed=1):
    def register(function):
        GEAR[gear_id] = (function, seed)
        return function
    return register


@gear("sword_short")
def sword_short(b):
    b.shade_range = (-0.2, 0.9)
    b.cyl(0.028, 0.028, 0.2, (0, 0, -0.1), "leather", 6)
    b.cyl(0.045, 0.045, 0.05, (0, 0, -0.15), "gold", 6)
    b.box((0.24, 0.05, 0.04), (0, 0, 0.1), "gold")
    b.box((0.075, 0.02, 0.6), (0, 0, 0.14), "steel")
    b.tri((-0.0375, 0, 0.74), (0.0375, 0, 0.74), (0, 0, 0.86), "steel", foliage=True)


@gear("lute")
def lute(b):
    b.shade_range = (-0.4, 0.6)
    b.blob(0.2, (0, 0.04, -0.12), "wood", squash=(1.0, 0.45, 1.25), rough=0.04)
    b.cyl(0.07, 0.07, 0.015, (0, -0.045, -0.1), "wood_dark", 10, rot=(math.pi / 2, 0, 0))
    b.box((0.06, 0.035, 0.46), (0, 0.0, 0.1), "wood_dark")
    b.box((0.1, 0.04, 0.12), (0, 0.02, 0.54), "wood_light", rot=(-0.35, 0, 0))
    for x in (-0.018, 0.0, 0.018):
        b.box((0.004, 0.004, 0.62), (x, -0.03, -0.1), "canvas_cream", jitter=0.0)


@gear("wizard_hat")
def wizard_hat(b):
    b.shade_range = (0.0, 0.8)
    b.cyl(0.42, 0.40, 0.035, (0, 0, 0), "robe_blue", 14)
    b.cyl(0.2, 0.13, 0.26, (0, 0, 0.03), "robe_blue_light", 12)
    b.cyl(0.205, 0.2, 0.06, (0, 0, 0.03), "gold", 12)
    b.cyl(0.13, 0.06, 0.24, (0, 0.01, 0.28), "robe_blue_light", 10, rot=(-0.25, 0, 0))
    b.cyl(0.06, 0.01, 0.22, (0, 0.07, 0.5), "robe_blue", 8, rot=(-0.8, 0, 0))


@gear("wizard_staff")
def wizard_staff(b):
    b.shade_range = (-1.0, 0.9)
    b.cyl(0.03, 0.026, 1.6, (0, 0, -0.95), "wood_dark", 6)
    b.cyl(0.04, 0.04, 0.05, (0, 0, -0.02), "gold", 6)
    for angle in (0, 2.09, 4.19):
        b.cyl(0.02, 0.012, 0.24, (math.cos(angle) * 0.07, math.sin(angle) * 0.07, 0.62), "gold", 5,
              rot=(-0.35 * math.sin(angle), 0.35 * math.cos(angle), 0))
    b.blob(0.1, (0, 0, 0.9), "crystal", rough=0.05, emit="crystal")


@gear("web_staff", seed=3)
def web_staff(b):
    b.shade_range = (-1.0, 0.9)
    b.cyl(0.032, 0.024, 1.55, (0, 0, -0.95), "bark_dark", 6, rot=(0.02, 0.03, 0))
    b.cyl(0.05, 0.03, 0.12, (0, 0, 0.56), "bone", 6)
    for i in range(6):
        angle = i / 6 * 6.28
        b.cyl(0.012, 0.004, 0.3, (math.cos(angle) * 0.05, math.sin(angle) * 0.05, 0.64), "bone", 4,
              rot=(-0.9 * math.sin(angle), 0.9 * math.cos(angle), 0))
    b.blob(0.085, (0, 0, 0.8), "arcane", rough=0.08, emit="arcane")


@gear("battle_axe")
def battle_axe(b):
    b.shade_range = (-0.4, 0.95)
    b.cyl(0.032, 0.03, 1.2, (0, 0, -0.35), "wood_dark", 6)
    b.cyl(0.04, 0.04, 0.2, (0, 0, -0.1), "leather", 6)
    b.box((0.1, 0.1, 0.2), (0, 0, 0.6), "steel_dark")
    for sign in (1, -1):
        b.quad((sign * 0.05, 0.0, 0.62), (sign * 0.05, 0.0, 0.78), (sign * 0.34, 0.0, 0.98), (sign * 0.36, 0.0, 0.42), "steel", foliage=True)
        b.tri((sign * 0.34, 0.0, 0.98), (sign * 0.42, 0.0, 0.7), (sign * 0.36, 0.0, 0.42), "steel", foliage=True)
    b.cyl(0.03, 0.002, 0.16, (0, 0, 0.84), "steel", 5)


@gear("pauldron_spiked")
def pauldron_spiked(b):
    b.shade_range = (-0.1, 0.3)
    b.blob(0.19, (0, 0, 0.02), "steel_dark", squash=(1.15, 1.0, 0.62), rough=0.06)
    b.cyl(0.2, 0.2, 0.03, (0, 0, -0.05), "leather", 10)
    for x, y, tilt in ((0.0, 0.0, 0.0), (0.11, 0.0, 0.5), (-0.11, 0.0, -0.5)):
        b.cyl(0.045, 0.003, 0.2, (x, y, 0.1), "bone", 6, rot=(0, tilt, 0))


@gear("bow")
def bow(b):
    b.shade_range = (-0.7, 0.7)
    points = [(0.0, -0.62), (0.1, -0.42), (0.14, -0.2), (0.1, 0.0), (0.14, 0.2), (0.1, 0.42), (0.0, 0.62)]
    for (y0, z0), (y1, z1) in zip(points[:-1], points[1:]):
        length = math.hypot(y1 - y0, z1 - z0)
        b.cyl(0.022, 0.022, length, (0, -y0, z0), "wood", 5, rot=(math.atan2(y1 - y0, z1 - z0), 0, 0))
    b.cyl(0.03, 0.03, 0.16, (0, -0.1, -0.08), "leather", 6)
    b.box((0.005, 0.005, 1.24), (0, 0, -0.62), "canvas_cream", jitter=0.0)


@gear("quiver")
def quiver(b):
    b.shade_range = (-0.3, 0.5)
    b.cyl(0.07, 0.085, 0.52, (0, 0, -0.26), "leather", 8, rot=(0, 0.3, 0))
    for dx, dy in ((0.02, 0.01), (-0.03, 0.02), (0.0, -0.03), (0.04, -0.02)):
        b.cyl(0.008, 0.008, 0.2, (dx + 0.08, dy, 0.24), "wood_light", 4, rot=(0, 0.3, 0))
        b.cyl(0.03, 0.004, 0.09, (dx + 0.14, dy, 0.42), "feather", 4, rot=(0, 0.3, 0))


def _cape(b, length, width, tone, trim, ragged, collar=True):
    b.shade_range = (-length, 0.1)
    columns, rows = 8, 6
    def point(i, j):
        u = i / columns - 0.5
        v = j / rows
        flare = 1.0 + 0.45 * v
        angle = u * 2.1
        radius = 0.24 * flare
        drop = length * v + (0.06 * ((i * 7 + 3) % 3) if ragged and j == rows else 0.0)
        return (math.sin(angle) * radius * (width / 0.5), 0.1 + math.cos(angle) * radius - 0.24 + 0.1 * v, -drop)
    for i in range(columns):
        for j in range(rows):
            b.quad(point(i, j), point(i + 1, j), point(i + 1, j + 1), point(i, j + 1), trim if j == rows - 1 else tone, foliage=True)
    if collar:
        b.cyl(0.26 * (width / 0.5), 0.2 * (width / 0.5), 0.1, (0, 0.02, -0.02), trim, 10)


@gear("cloak_blue")
def cloak_blue(b):
    _cape(b, 1.05, 0.5, "robe_blue", "gold", False)


@gear("mantle_purple", seed=5)
def mantle_purple(b):
    _cape(b, 0.75, 0.62, "robe_purple", "robe_purple_dark", True, collar=False)


@gear("cape_grey", seed=7)
def cape_grey(b):
    _cape(b, 0.6, 0.55, "feather_dark", "feather", True, collar=False)


def main():
    os.makedirs(OUT, exist_ok=True)
    for gear_id, (function, seed) in GEAR.items():
        bpy.ops.wm.read_factory_settings(use_empty=True)
        builder = kit.Builder(seed)
        function(builder)
        obj = builder.finish(gear_id)
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, gear_id + ".glb"), export_format="GLB", use_selection=True, export_apply=True,
                                  export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
        print("built", gear_id, [round(v, 2) for v in obj.dimensions])


if __name__ == "__main__":
    main()

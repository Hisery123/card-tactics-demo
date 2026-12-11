"""Builds the modular low-poly environment kit (forest, camp, mine) as GLB.

    blender --background --python tools/blender/environment/build_environment_kit.py
    optional:  -- --only pine_a,chest_closed

Every asset is generated from code: no external source models and no absolute
paths. Output: art/environments/kit/models/<set>/<id>.glb plus kit_manifest.json
(collision proxy, light and tags per asset), which
tools/world/build_kit_scenes.gd turns into wrapper scenes and prop definitions.

Conventions (docs/ENVIRONMENT_ASSET_SPEC.md): metres, Z-up here / Y-up in
Godot, pivot at the ground contact centre, colour in vertex colours (COLOR_0),
one shared opaque material, one double-sided foliage material, and small
emissive materials for lights, crystals and runes.
"""

import argparse
import json
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "art", "environments", "kit")

# ------------------------------------------------------------------ palette
C = {
    "bark": (0.30, 0.19, 0.11), "bark_dark": (0.20, 0.12, 0.07), "wood": (0.52, 0.34, 0.18),
    "wood_light": (0.68, 0.48, 0.27), "wood_dark": (0.33, 0.20, 0.11), "plank": (0.58, 0.40, 0.22),
    "pine_dark": (0.07, 0.24, 0.16), "pine": (0.11, 0.36, 0.20), "pine_light": (0.22, 0.50, 0.25),
    "leaf_dark": (0.16, 0.38, 0.10), "leaf": (0.30, 0.56, 0.14), "leaf_light": (0.52, 0.72, 0.22),
    "grass": (0.33, 0.58, 0.17), "grass_tip": (0.62, 0.80, 0.30),
    "rock": (0.52, 0.47, 0.42), "rock_dark": (0.33, 0.29, 0.28), "rock_light": (0.72, 0.66, 0.56),
    "cave": (0.16, 0.20, 0.30), "cave_dark": (0.08, 0.10, 0.17), "cave_light": (0.30, 0.38, 0.52),
    "canvas_red": (0.70, 0.22, 0.16), "canvas_cream": (0.88, 0.80, 0.62), "canvas_teal": (0.16, 0.46, 0.42),
    "canvas_green": (0.28, 0.52, 0.30), "rope": (0.62, 0.52, 0.34), "iron": (0.22, 0.23, 0.26),
    "gold": (0.95, 0.72, 0.20), "sack": (0.66, 0.56, 0.38), "stone": (0.55, 0.55, 0.58),
    "stone_dark": (0.36, 0.36, 0.40), "black": (0.02, 0.02, 0.03), "flower": (0.52, 0.36, 0.86),
    "flower_blue": (0.30, 0.48, 0.92), "flower_white": (0.92, 0.90, 0.84), "mushroom": (0.78, 0.20, 0.16),
    "ore": (0.24, 0.62, 0.72), "moss": (0.30, 0.46, 0.16),
    # Base colours of emissive parts (the emissive material supplies the glow).
    "lantern": (1.0, 0.74, 0.36), "fire": (1.0, 0.48, 0.10), "fire_core": (1.0, 0.86, 0.35),
    "crystal": (0.25, 0.85, 1.0), "rune": (0.35, 0.75, 1.0), "arcane": (0.72, 0.38, 1.0),
    # Character gear.
    "steel": (0.62, 0.64, 0.68), "steel_dark": (0.36, 0.37, 0.42), "leather": (0.42, 0.26, 0.14), "robe_blue": (0.13, 0.22, 0.52),
    "robe_blue_light": (0.22, 0.36, 0.72), "robe_purple": (0.34, 0.16, 0.46), "robe_purple_dark": (0.20, 0.09, 0.30),
    "bone": (0.86, 0.82, 0.70), "feather": (0.66, 0.68, 0.72), "feather_dark": (0.40, 0.42, 0.48), "blood": (0.50, 0.10, 0.08),
}
EMIT = {
    "fire": ((1.0, 0.48, 0.10), 2.0), "fire_core": ((1.0, 0.86, 0.35), 2.4), "lantern": ((1.0, 0.74, 0.36), 2.0),
    "crystal": ((0.25, 0.85, 1.0), 1.25), "rune": ((0.35, 0.75, 1.0), 1.6), "ore_glow": ((0.30, 0.90, 1.0), 0.9),
    "daylight": ((1.0, 0.95, 0.80), 1.5), "arcane": ((0.72, 0.38, 1.0), 1.5),
}


def encode(value):
    """Palette values are the colours wanted on screen. The exporter linearises
    byte colours and Godot's importer linearises COLOR_0 again, so pre-apply one
    inverse step. Verified by rendering the kit in Godot 4.7."""
    return value ** (1.0 / 2.2)


class Builder:
    """Accumulates coloured primitives into one mesh."""

    def __init__(self, seed=1):
        self.bm = bmesh.new()
        self.color = self.bm.loops.layers.color.new("Col")
        self.rng = random.Random(seed)
        self.emit_slots = []      # emissive material names, slot index = position + 2
        self.shade_range = (0.0, 1.0)

    def _paint(self, faces, color, slot=0, jitter=0.07, gradient=True):
        for face in faces:
            face.material_index = slot
            k = 1.0 + (self.rng.random() - 0.5) * 2.0 * jitter
            for loop in face.loops:
                shade = 1.0
                if gradient and slot == 0:
                    low, high = self.shade_range
                    t = 0.0 if high <= low else min(max((loop.vert.co.z - low) / (high - low), 0.0), 1.0)
                    shade = 0.62 + 0.38 * t
                loop[self.color] = tuple(encode(min(channel * k * shade, 1.0)) for channel in color) + (1.0,)

    def _slot(self, emit, foliage):
        if emit:
            if emit not in self.emit_slots:
                self.emit_slots.append(emit)
            return 2 + self.emit_slots.index(emit)
        return 1 if foliage else 0

    def _add(self, geometry, color, emit=None, foliage=False, jitter=0.07):
        verts = [v for v in geometry["verts"]]
        faces = set()
        for v in verts:
            faces.update(v.link_faces)
        self._paint(faces, color if isinstance(color, tuple) else C[color], self._slot(emit, foliage), jitter)
        return verts

    @staticmethod
    def _matrix(pos, rot=(0, 0, 0), scale=(1, 1, 1)):
        m = Matrix.Translation(Vector(pos))
        m = m @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
        return m @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))

    def box(self, size, pos, color, rot=(0, 0, 0), **kw):
        """Box with its base centre at `pos`."""
        m = self._matrix(pos, rot) @ Matrix.Translation((0, 0, size[2] / 2)) @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
        return self._add(bmesh.ops.create_cube(self.bm, size=1.0, matrix=m), color, **kw)

    def cyl(self, r1, r2, height, pos, color, segments=8, rot=(0, 0, 0), **kw):
        """Tapered prism / cone with its base centre at `pos`."""
        m = self._matrix(pos, rot) @ Matrix.Translation((0, 0, height / 2))
        return self._add(bmesh.ops.create_cone(self.bm, cap_ends=True, cap_tris=False, segments=segments,
                                               radius1=r1, radius2=max(r2, 0.0001), depth=height, matrix=m), color, **kw)

    def blob(self, radius, pos, color, squash=(1, 1, 1), rough=0.22, subdiv=2, **kw):
        m = self._matrix(pos, (0, 0, self.rng.random() * 6.28), squash)
        geometry = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius, matrix=m)
        offset = Vector((self.rng.random() * 50, self.rng.random() * 50, self.rng.random() * 50))
        centre = Vector(pos)
        for v in geometry["verts"]:
            n = noise.noise((v.co - centre) * (1.3 / max(radius, 0.01)) + offset)
            v.co = centre + (v.co - centre) * (1.0 + n * rough)
        return self._add(geometry, color, **kw)

    def tri(self, a, b, c, color, **kw):
        verts = [self.bm.verts.new(p) for p in (a, b, c)]
        face = self.bm.faces.new(verts)
        self._paint([face], color if isinstance(color, tuple) else C[color], self._slot(kw.get("emit"), kw.get("foliage", False)), 0.1, False)

    def quad(self, a, b, c, d, color, **kw):
        verts = [self.bm.verts.new(p) for p in (a, b, c, d)]
        face = self.bm.faces.new(verts)
        self._paint([face], color if isinstance(color, tuple) else C[color], self._slot(kw.get("emit"), kw.get("foliage", False)), 0.06, False)

    def finish(self, name):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces[:])
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        attribute = mesh.color_attributes.get("Col")
        if attribute is not None:                 # the glTF exporter writes the active colour as COLOR_0
            mesh.color_attributes.active_color = attribute
            mesh.color_attributes.render_color_index = mesh.color_attributes.find("Col")
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(material_opaque())
        mesh.materials.append(material_foliage())
        for emit in self.emit_slots:
            mesh.materials.append(material_emissive(emit))
        return obj


def _vertex_color_material(name, double_sided):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    material.use_backface_culling = not double_sided
    principled = material.node_tree.nodes["Principled BSDF"]
    attribute = material.node_tree.nodes.new("ShaderNodeVertexColor")
    attribute.layer_name = "Col"
    material.node_tree.links.new(attribute.outputs["Color"], principled.inputs["Base Color"])
    principled.inputs["Roughness"].default_value = 0.88
    principled.inputs["Metallic"].default_value = 0.0
    return material


def material_opaque():
    return _vertex_color_material("M_EnvKit", False)


def material_foliage():
    return _vertex_color_material("M_EnvKitFoliage", True)


def material_emissive(key):
    name = "M_EnvEmit_" + key
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    color, strength = EMIT[key]
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    principled = material.node_tree.nodes["Principled BSDF"]
    principled.inputs["Base Color"].default_value = (*color, 1.0)
    principled.inputs["Emission Color"].default_value = (*color, 1.0)
    principled.inputs["Emission Strength"].default_value = strength
    principled.inputs["Roughness"].default_value = 0.4
    return material


# ------------------------------------------------------------------- assets
ASSETS = {}


def asset(asset_id, group, tags, collision=None, light=None, footprint=(1, 1), seed=1):
    def register(function):
        ASSETS[asset_id] = {"build": function, "group": group, "tags": tags, "collision": collision,
                            "light": light, "footprint": footprint, "seed": seed}
        return function
    return register


def _pine(b, height, tiers, radius):
    b.shade_range = (0.0, height)
    trunk_h = height * 0.34
    b.cyl(radius * 0.16, radius * 0.07, height * 0.8, (0, 0, 0), "bark", 7)
    for i in range(tiers):
        t = i / max(tiers - 1, 1)
        r = radius * (1.0 - 0.62 * t)
        h = (height - trunk_h) / tiers * 1.75
        z = trunk_h * 0.62 + (height - trunk_h) * t * 0.80
        tone = tuple(C["pine_dark"][k] + (C["pine_light"][k] - C["pine_dark"][k]) * (0.2 + 0.8 * t) for k in range(3))
        verts = b.cyl(r, r * 0.12, h, (b.rng.uniform(-0.08, 0.08), b.rng.uniform(-0.08, 0.08), z), tone, 12,
                      rot=(b.rng.uniform(-0.05, 0.05), b.rng.uniform(-0.05, 0.05), b.rng.random() * 6.28), foliage=False)
        low = min(v.co.z for v in verts)
        for index, v in enumerate(v for v in verts if abs(v.co.z - low) < 0.02):      # jagged skirt
            v.co.z -= 0.28 * r * (index % 2)
            v.co.xy *= 1.0 + 0.12 * (index % 2)


@asset("pine_a", "forest", ["tree", "forest"], collision=("cylinder", 0.35, 3.0), footprint=(2, 2), seed=3)
def pine_a(b):
    _pine(b, 7.2, 6, 1.9)


@asset("pine_b", "forest", ["tree", "forest"], collision=("cylinder", 0.3, 3.0), footprint=(2, 2), seed=7)
def pine_b(b):
    _pine(b, 5.4, 5, 1.6)


@asset("pine_sapling", "forest", ["tree", "forest"], seed=9)
def pine_sapling(b):
    _pine(b, 2.6, 3, 0.9)


@asset("broadleaf_a", "forest", ["tree", "forest"], collision=("cylinder", 0.4, 3.0), footprint=(2, 2), seed=11)
def broadleaf_a(b):
    b.shade_range = (0.0, 6.0)
    b.cyl(0.34, 0.2, 2.9, (0, 0, 0), "bark", 7, rot=(0.04, 0.03, 0))
    b.cyl(0.16, 0.08, 1.4, (0.1, 0, 2.3), "bark", 5, rot=(0.0, 0.7, 0.4))
    b.cyl(0.14, 0.07, 1.3, (-0.1, 0, 2.2), "bark", 5, rot=(0.0, -0.8, 1.9))
    for pos, r, tone in (((0, 0, 4.2), 1.75, "leaf"), ((1.15, 0.4, 3.5), 1.15, "leaf_dark"), ((-1.1, -0.3, 3.6), 1.2, "leaf_dark"),
                         ((0.2, -1.0, 3.9), 1.1, "leaf"), ((0.1, 0.7, 5.0), 1.05, "leaf_light")):
        b.blob(r, pos, tone, squash=(1, 1, 0.82), rough=0.25)


@asset("broadleaf_b", "forest", ["tree", "forest"], collision=("cylinder", 0.3, 2.5), footprint=(2, 2), seed=13)
def broadleaf_b(b):
    b.shade_range = (0.0, 4.4)
    b.cyl(0.26, 0.15, 2.2, (0, 0, 0), "bark", 7, rot=(-0.05, 0.02, 0))
    for pos, r, tone in (((0, 0, 3.1), 1.3, "leaf"), ((0.7, 0.2, 2.6), 0.85, "leaf_dark"), ((-0.6, 0.3, 2.7), 0.8, "leaf_dark"), ((0, -0.2, 3.9), 0.75, "leaf_light")):
        b.blob(r, pos, tone, squash=(1, 1, 0.85), rough=0.25)


@asset("stump", "forest", ["forest", "detail"], collision=("cylinder", 0.45, 0.6))
def stump(b):
    b.shade_range = (0.0, 0.7)
    b.cyl(0.5, 0.38, 0.55, (0, 0, 0), "bark", 9)
    b.cyl(0.36, 0.36, 0.04, (0, 0, 0.55), "wood_light", 9)
    for angle in (0.3, 2.2, 4.1):
        b.cyl(0.16, 0.05, 0.6, (math.cos(angle) * 0.38, math.sin(angle) * 0.38, 0.0), "bark", 5, rot=(0, 1.2, angle))


@asset("fallen_log", "forest", ["forest", "detail"], collision=("box", 2.6, 0.6, 0.6))
def fallen_log(b):
    b.shade_range = (0.0, 0.6)
    b.cyl(0.3, 0.26, 2.6, (-1.3, 0, 0.3), "bark", 8, rot=(0, math.pi / 2, 0))
    b.cyl(0.24, 0.22, 0.03, (-1.32, 0, 0.3), "wood_light", 8, rot=(0, math.pi / 2, 0))
    b.cyl(0.2, 0.2, 0.03, (1.3, 0, 0.3), "wood_light", 8, rot=(0, math.pi / 2, 0))
    b.cyl(0.08, 0.04, 0.5, (0.3, 0.1, 0.45), "bark", 5, rot=(0.6, 0, 0))
    b.blob(0.22, (-0.5, 0.05, 0.52), "moss", squash=(1.6, 1, 0.4))


@asset("grass_tuft", "forest", ["groundcover"], seed=5)
def grass_tuft(b):
    for i in range(7):
        angle = i / 7 * 6.28 + b.rng.random() * 0.5
        lean = b.rng.uniform(0.08, 0.24)
        height = b.rng.uniform(0.28, 0.5)
        base = Vector((math.cos(angle) * 0.06, math.sin(angle) * 0.06, 0))
        side = Vector((-math.sin(angle), math.cos(angle), 0)) * 0.045
        tip = base + Vector((math.cos(angle) * lean, math.sin(angle) * lean, height))
        b.tri(base - side, base + side, tip, "grass", foliage=True)
    for face in b.bm.faces:                       # light tips for a painted gradient
        for loop in face.loops:
            if loop.vert.co.z > 0.1:
                loop[b.color] = tuple(encode(channel) for channel in C["grass_tip"]) + (1.0,)


def _flowers(b, petal):
    for i in range(9):
        x, y = b.rng.uniform(-0.45, 0.45), b.rng.uniform(-0.45, 0.45)
        h = b.rng.uniform(0.3, 0.6)
        b.cyl(0.015, 0.012, h, (x, y, 0), "leaf_dark", 4, jitter=0.0)
        for k in range(4):
            b.cyl(0.07 - k * 0.012, 0.03, 0.07, (x, y, h + k * 0.06), petal, 5, jitter=0.12)
    for i in range(6):
        angle = b.rng.random() * 6.28
        p = Vector((b.rng.uniform(-0.4, 0.4), b.rng.uniform(-0.4, 0.4), 0))
        d = Vector((math.cos(angle), math.sin(angle), 0))
        b.tri(p - d.cross(Vector((0, 0, 1))) * 0.05, p + d.cross(Vector((0, 0, 1))) * 0.05, p + d * 0.2 + Vector((0, 0, 0.22)), "leaf", foliage=True)


@asset("flowers_purple", "forest", ["forest", "detail", "flower"], seed=21)
def flowers_purple(b):
    _flowers(b, "flower")


@asset("flowers_blue", "forest", ["forest", "detail", "flower"], seed=22)
def flowers_blue(b):
    _flowers(b, "flower_blue")


@asset("mushrooms", "forest", ["forest", "detail"], seed=23)
def mushrooms(b):
    for x, y, s in ((0, 0, 1.0), (0.22, 0.1, 0.7), (-0.15, 0.2, 0.55), (0.05, -0.22, 0.45)):
        b.cyl(0.05 * s, 0.04 * s, 0.22 * s, (x, y, 0), "flower_white", 6)
        b.cyl(0.17 * s, 0.03 * s, 0.11 * s, (x, y, 0.2 * s), "mushroom", 8)


def _boulder(b, radius, tone, dark, pieces):
    b.shade_range = (0.0, radius * 1.5)
    for i in range(pieces):
        angle = b.rng.random() * 6.28
        dist = 0.0 if i == 0 else radius * b.rng.uniform(0.45, 0.8)
        r = radius * (1.0 if i == 0 else b.rng.uniform(0.35, 0.6))
        b.blob(r, (math.cos(angle) * dist, math.sin(angle) * dist, r * 0.42), tone if i % 2 == 0 else dark,
               squash=(1.0, b.rng.uniform(0.75, 1.0), b.rng.uniform(0.7, 1.05)), rough=0.42, subdiv=2)


@asset("cliff_rock_a", "forest", ["rock", "cliff"], collision=("cylinder", 1.6, 2.6), footprint=(2, 2), seed=31)
def cliff_rock_a(b):
    _boulder(b, 1.9, "rock", "rock_dark", 4)
    b.blob(0.6, (0.3, 0.2, 2.2), "moss", squash=(1.5, 1.3, 0.3), rough=0.2)


@asset("cliff_rock_b", "forest", ["rock", "cliff"], collision=("cylinder", 1.1, 2.0), seed=32)
def cliff_rock_b(b):
    _boulder(b, 1.3, "rock_light", "rock", 3)


@asset("pebbles", "forest", ["rock", "detail"], seed=33)
def pebbles(b):
    b.shade_range = (0.0, 0.3)
    for i in range(5):
        b.blob(b.rng.uniform(0.1, 0.24), (b.rng.uniform(-0.5, 0.5), b.rng.uniform(-0.5, 0.5), 0.06), "rock" if i % 2 else "rock_light",
               squash=(1, 0.9, 0.6), rough=0.3, subdiv=1)


# --- camp
@asset("merchant_stall", "camp", ["camp", "building"], collision=("box", 3.4, 2.4, 2.6), footprint=(2, 2),
       light={"color": EMIT["lantern"][0], "energy": 1.6, "range": 7.0, "height": 2.2})
def merchant_stall(b):
    b.shade_range = (0.0, 3.2)
    for x in (-1.6, 1.6):
        for y in (-1.0, 1.0):
            b.cyl(0.09, 0.08, 2.9 if y > 0 else 2.3, (x, y, 0), "wood_dark", 6)
    stripes = 8
    for i in range(stripes):                      # striped canvas roof, sloping to the front
        x0 = -1.9 + i * 3.8 / stripes
        x1 = x0 + 3.8 / stripes
        tone = "canvas_red" if i % 2 == 0 else "canvas_cream"
        b.quad((x0, -1.35, 2.25), (x1, -1.35, 2.25), (x1, 1.2, 3.0), (x0, 1.2, 3.0), tone, foliage=True)
        b.tri((x0, -1.35, 2.25), ((x0 + x1) / 2, -1.38, 1.98), (x1, -1.35, 2.25), tone, foliage=True)
    b.box((3.3, 0.85, 0.95), (0, -0.75, 0), "wood")
    b.box((3.4, 0.95, 0.07), (0, -0.75, 0.95), "wood_light")
    b.box((3.0, 0.5, 1.5), (0, 0.85, 0), "wood_dark")
    for i, x in enumerate((-1.2, -0.7, -0.1, 0.5, 1.1)):
        tone = ("canvas_teal", "gold", "canvas_red", "sack", "flower_blue")[i]
        b.cyl(0.13, 0.09, 0.3, (x, -0.75, 1.02), tone, 7)
    b.box((0.5, 0.4, 0.3), (1.25, 0.8, 1.5), "sack")
    b.box((0.45, 0.4, 0.4), (-0.9, 0.8, 1.5), "wood_light")
    b.cyl(0.02, 0.02, 0.5, (0, -1.25, 1.85), "rope", 4)
    b.box((0.2, 0.2, 0.26), (0, -1.25, 1.6), "lantern", emit="lantern")
    b.box((0.26, 0.26, 0.04), (0, -1.25, 1.86), "iron")


@asset("tent_a", "camp", ["camp", "building"], collision=("box", 2.6, 3.0, 2.0), footprint=(2, 2))
def tent_a(b):
    b.shade_range = (0.0, 2.2)
    for y0, y1, tone in ((-1.5, -0.5, "canvas_teal"), (-0.5, 0.5, "canvas_green"), (0.5, 1.5, "canvas_teal")):
        b.quad((-1.35, y0, 0), (-1.35, y1, 0), (0, y1, 2.1), (0, y0, 2.1), tone, foliage=True)
        b.quad((1.35, y1, 0), (1.35, y0, 0), (0, y0, 2.1), (0, y1, 2.1), tone, foliage=True)
    b.tri((-1.35, 1.5, 0), (1.35, 1.5, 0), (0, 1.5, 2.1), "canvas_green", foliage=True)
    b.tri((-1.35, -1.5, 0), (-0.35, -1.5, 0), (0, -1.5, 2.1), "canvas_green", foliage=True)
    b.tri((0.35, -1.5, 0), (1.35, -1.5, 0), (0, -1.5, 2.1), "canvas_green", foliage=True)
    b.tri((-0.35, -1.45, 0), (0.35, -1.45, 0), (0, -1.45, 1.5), "black", foliage=True)
    b.cyl(0.05, 0.05, 2.3, (0, -1.55, 0), "wood_dark", 5)
    b.cyl(0.05, 0.05, 2.3, (0, 1.55, 0), "wood_dark", 5)


@asset("campfire", "camp", ["camp", "light"], collision=("cylinder", 0.7, 0.5),
       light={"color": EMIT["fire"][0], "energy": 2.4, "range": 9.0, "height": 0.9})
def campfire(b):
    b.shade_range = (0.0, 0.5)
    for i in range(9):
        angle = i / 9 * 6.28
        b.blob(0.17, (math.cos(angle) * 0.62, math.sin(angle) * 0.62, 0.08), "rock" if i % 2 else "rock_dark", squash=(1, 1, 0.75), rough=0.3, subdiv=1)
    for angle in (0.2, 1.3, 2.4):
        b.cyl(0.09, 0.08, 1.0, (math.cos(angle) * -0.45, math.sin(angle) * -0.45, 0.12), "wood_dark", 6, rot=(0, 1.35, angle))
    b.cyl(0.3, 0.02, 0.85, (0, 0, 0.15), "fire", 6, emit="fire")
    b.cyl(0.17, 0.02, 0.6, (0.05, 0.02, 0.15), "fire_core", 5, emit="fire_core")
    b.cyl(0.15, 0.02, 0.5, (-0.16, 0.1, 0.12), "fire", 5, emit="fire")


@asset("crate", "camp", ["camp", "container"], collision=("box", 0.9, 0.9, 0.9))
def crate(b):
    b.shade_range = (0.0, 0.9)
    b.box((0.84, 0.84, 0.84), (0, 0, 0), "wood")
    for z in (0.0, 0.76):
        b.box((0.92, 0.92, 0.09), (0, 0, z), "wood_dark")
    for x, y in ((-0.42, -0.42), (0.42, -0.42), (-0.42, 0.42), (0.42, 0.42)):
        b.box((0.1, 0.1, 0.85), (x, y, 0), "wood_dark")


@asset("barrel", "camp", ["camp", "container"], collision=("cylinder", 0.42, 1.0))
def barrel(b):
    b.shade_range = (0.0, 1.0)
    b.cyl(0.34, 0.42, 0.5, (0, 0, 0), "wood", 10)
    b.cyl(0.42, 0.34, 0.5, (0, 0, 0.5), "wood", 10)
    for z in (0.12, 0.46, 0.82):
        b.cyl(0.44 if z == 0.46 else 0.4, 0.44 if z == 0.46 else 0.4, 0.06, (0, 0, z), "iron", 10)
    b.cyl(0.3, 0.3, 0.03, (0, 0, 1.0), "wood_light", 10)


@asset("sack_pile", "camp", ["camp", "container"], collision=("cylinder", 0.6, 0.6))
def sack_pile(b):
    b.shade_range = (0.0, 0.8)
    for pos in ((0, 0, 0.22), (0.5, 0.1, 0.2), (0.22, 0.42, 0.2), (0.25, 0.15, 0.58)):
        b.blob(0.32, pos, "sack", squash=(1.1, 0.85, 0.7), rough=0.15, subdiv=1)
    b.cyl(0.07, 0.1, 0.12, (0.25, 0.15, 0.8), "rope", 5)


@asset("lantern_post", "camp", ["camp", "light"], collision=("cylinder", 0.15, 2.6),
       light={"color": EMIT["lantern"][0], "energy": 1.8, "range": 8.0, "height": 2.3})
def lantern_post(b):
    b.shade_range = (0.0, 2.9)
    b.cyl(0.11, 0.08, 2.8, (0, 0, 0), "wood_dark", 6)
    b.box((0.75, 0.08, 0.08), (0.3, 0, 2.6), "wood_dark")
    b.cyl(0.015, 0.015, 0.28, (0.6, 0, 2.32), "iron", 4)
    b.box((0.24, 0.24, 0.05), (0.6, 0, 2.28), "iron")
    b.box((0.19, 0.19, 0.28), (0.6, 0, 2.0), "lantern", emit="lantern")
    b.box((0.24, 0.24, 0.04), (0.6, 0, 1.97), "iron")
    b.blob(0.2, (0, 0, 0.05), "rock", squash=(1.2, 1.2, 0.5), subdiv=1)


@asset("fence", "camp", ["camp", "barrier"], collision=("box", 2.0, 0.2, 1.0))
def fence(b):
    b.shade_range = (0.0, 1.1)
    for x in (-0.95, 0.95):
        b.cyl(0.08, 0.07, 1.1, (x, 0, 0), "wood_dark", 6)
    b.box((2.0, 0.06, 0.12), (0, 0, 0.72), "wood", rot=(0, 0.04, 0))
    b.box((2.0, 0.06, 0.12), (0, 0, 0.34), "wood", rot=(0, -0.03, 0))


@asset("signpost", "camp", ["camp", "detail"], collision=("cylinder", 0.12, 1.8))
def signpost(b):
    b.shade_range = (0.0, 2.1)
    b.cyl(0.08, 0.07, 2.0, (0, 0, 0), "wood_dark", 6, rot=(0.03, 0.02, 0))
    b.box((1.0, 0.06, 0.3), (0.22, -0.06, 1.5), "wood_light", rot=(0, 0, 0.1))
    b.box((0.85, 0.06, 0.26), (-0.18, -0.06, 1.1), "wood", rot=(0, 0, -0.15))
    b.tri((0.72, -0.09, 1.5), (0.72, -0.09, 1.8), (0.95, -0.09, 1.65), "wood_light")


@asset("log_bench", "camp", ["camp", "detail"], collision=("box", 1.8, 0.5, 0.5))
def log_bench(b):
    b.shade_range = (0.0, 0.55)
    b.cyl(0.24, 0.24, 1.8, (-0.9, 0, 0.3), "bark", 8, rot=(0, math.pi / 2, 0))
    b.box((1.7, 0.4, 0.06), (0, 0, 0.47), "wood_light")
    for x in (-0.6, 0.6):
        b.cyl(0.14, 0.16, 0.3, (x, 0, 0), "bark_dark", 6)


@asset("banner_pole", "camp", ["camp", "detail"], collision=("cylinder", 0.12, 3.5))
def banner_pole(b):
    b.shade_range = (0.0, 4.2)
    b.cyl(0.08, 0.06, 4.2, (0, 0, 0), "wood_dark", 6)
    b.box((1.0, 0.05, 0.05), (0.42, 0, 3.9), "wood_dark")
    b.quad((0.02, 0.02, 3.9), (0.9, 0.02, 3.9), (0.9, 0.02, 2.5), (0.02, 0.02, 2.5), "canvas_red", foliage=True)
    b.tri((0.02, 0.02, 2.5), (0.9, 0.02, 2.5), (0.46, 0.02, 2.05), "canvas_red", foliage=True)
    b.quad((0.3, 0.0, 3.45), (0.62, 0.0, 3.45), (0.62, 0.0, 2.95), (0.3, 0.0, 2.95), "gold", foliage=True)


@asset("waypoint_stone", "camp", ["waypoint", "light"],
       light={"color": EMIT["rune"][0], "energy": 1.4, "range": 6.0, "height": 1.0})
def waypoint_stone(b):
    b.shade_range = (0.0, 2.4)
    b.cyl(1.25, 1.15, 0.16, (0, 0, 0), "stone_dark", 14)
    b.cyl(1.05, 1.05, 0.06, (0, 0, 0.16), "stone", 14)
    for i in range(12):                           # rune ring
        angle = i / 12 * 6.28
        b.box((0.2, 0.07, 0.02), (math.cos(angle) * 0.82, math.sin(angle) * 0.82, 0.22), "rune", rot=(0, 0, angle + 1.57), emit="rune")
    b.cyl(0.34, 0.34, 0.02, (0, 0, 0.22), "rune", 6, emit="rune")
    for angle, h in ((0.6, 2.2), (2.7, 1.7), (4.6, 1.95)):
        x, y = math.cos(angle) * 1.0, math.sin(angle) * 1.0
        b.cyl(0.2, 0.11, h, (x, y, 0.1), "stone", 5, rot=(0.05, 0.04, angle))
        b.box((0.06, 0.03, h * 0.4), (x * 0.86, y * 0.86, h * 0.3), "rune", rot=(0, 0, angle + 1.57), emit="rune")


# --- interactables
def _chest(b, opened):
    b.shade_range = (0.0, 1.1)
    b.box((1.2, 0.8, 0.55), (0, 0, 0), "wood")
    for x in (-0.55, 0.0, 0.55):
        b.box((0.1, 0.84, 0.57), (x, 0, 0), "iron")
    b.box((1.26, 0.86, 0.06), (0, 0, 0.5), "gold")
    lid_rot = (-1.9 if opened else 0.0, 0, 0)
    hinge = (0, 0.4, 0.56)
    for dx, tone, width in ((0, "wood_dark", 1.2), (-0.55, "iron", 0.1), (0.55, "iron", 0.1), (0, "iron", 0.1)):
        m_size = (width, 0.8, 0.3)
        verts = b.box(m_size, (dx, -0.4, 0.0), tone)
        rotation = Matrix.Translation(Vector(hinge)) @ Matrix.Rotation(lid_rot[0], 4, "X")
        for v in verts:
            v.co = rotation @ v.co
    if opened:
        b.blob(0.42, (0, 0, 0.4), "gold", squash=(1.25, 0.8, 0.45), rough=0.3, subdiv=1)
    else:
        b.box((0.16, 0.06, 0.2), (0, -0.43, 0.4), "gold")


@asset("chest_closed", "props", ["interactable", "chest"], collision=None)
def chest_closed(b):
    _chest(b, False)


@asset("chest_open", "props", ["interactable", "chest"], collision=None)
def chest_open(b):
    _chest(b, True)


def _ore(b, rich):
    b.shade_range = (0.0, 1.4)
    b.blob(0.75, (0, 0, 0.35), "rock_dark", squash=(1.15, 1.0, 0.8), rough=0.35, subdiv=1)
    b.blob(0.45, (0.55, 0.3, 0.2), "rock", squash=(1, 1, 0.8), rough=0.35, subdiv=1)
    if rich:
        for x, y, z, h, tilt in ((0.0, 0.0, 0.7, 0.75, 0.1), (-0.35, 0.15, 0.55, 0.5, -0.5), (0.3, -0.25, 0.6, 0.55, 0.45), (0.55, 0.3, 0.45, 0.4, 0.3)):
            b.cyl(0.14, 0.02, h, (x, y, z), "ore", 6, rot=(tilt, tilt * 0.5, 0), emit="ore_glow")


@asset("ore_rich", "props", ["interactable", "ore"])
def ore_rich(b):
    _ore(b, True)


@asset("ore_depleted", "props", ["interactable", "ore"])
def ore_depleted(b):
    _ore(b, False)


# --- mine
def _portal(b, interior_emit):
    b.shade_range = (0.0, 4.2)
    for x in (-1.75, 1.75):
        b.cyl(0.24, 0.2, 3.3, (x, 0, 0), "wood_dark", 6)
        b.box((0.16, 0.16, 1.5), (x * 0.74, 0, 2.2), "wood", rot=(0, 0.75 if x < 0 else -0.75, 0))
    b.box((4.3, 0.42, 0.38), (0, 0, 3.15), "wood_dark")
    b.box((4.0, 0.3, 0.75), (0, 0.05, 3.5), "plank")
    for x in (-1.3, -0.45, 0.4, 1.25):
        b.box((0.06, 0.34, 0.75), (x, 0.05, 3.5), "wood_dark")
    if interior_emit:
        b.quad((-1.55, 0.12, 0), (1.55, 0.12, 0), (1.55, 0.12, 3.15), (-1.55, 0.12, 3.15), "flower_white", emit="daylight")
    else:
        b.box((3.1, 0.5, 3.15), (0, 0.4, 0), "black", jitter=0.0)
    b.box((3.4, 0.9, 0.1), (0, -0.5, 0), "plank")
    b.cyl(0.015, 0.015, 0.4, (0, -0.25, 2.78), "iron", 4)
    b.box((0.22, 0.22, 0.3), (0, -0.25, 2.5), "lantern", emit="lantern")


@asset("mine_entrance", "mine", ["mine", "building", "interactable"], footprint=(3, 2),
       light={"color": EMIT["lantern"][0], "energy": 1.8, "range": 8.0, "height": 2.4})
def mine_entrance(b):
    _portal(b, False)
    for x, r in ((-3.0, 1.5), (3.0, 1.6), (-2.2, 1.0), (2.3, 0.9)):
        b.blob(r, (x, 0.9, r * 0.6), "rock" if abs(x) > 2.5 else "rock_dark", squash=(1, 1, 1.25), rough=0.35, subdiv=1)
    b.blob(1.7, (0, 1.6, 3.6), "rock", squash=(2.0, 1.0, 0.8), rough=0.3, subdiv=1)


@asset("mine_exit", "mine", ["mine", "building", "interactable"], footprint=(3, 2),
       light={"color": EMIT["daylight"][0], "energy": 2.6, "range": 10.0, "height": 2.0})
def mine_exit(b):
    _portal(b, True)


@asset("rail_straight", "mine", ["mine", "detail"])
def rail_straight(b):
    b.shade_range = (0.0, 0.2)
    for i in range(4):
        b.box((1.3, 0.22, 0.08), (0, -0.75 + i * 0.5, 0), "wood_dark")
    for x in (-0.45, 0.45):
        b.box((0.08, 2.0, 0.08), (x, 0, 0.08), "iron")


@asset("mine_cart", "mine", ["mine", "detail"], collision=("box", 1.2, 1.7, 1.1))
def mine_cart(b):
    b.shade_range = (0.0, 1.2)
    verts = b.box((1.1, 1.5, 0.7), (0, 0, 0.3), "wood")
    for v in verts:
        if v.co.z < 0.4:
            v.co.x *= 0.72
            v.co.y *= 0.8
    b.box((1.16, 1.56, 0.07), (0, 0, 0.96), "iron")
    for x in (-0.48, 0.48):
        for y in (-0.45, 0.45):
            b.cyl(0.2, 0.2, 0.08, (x - 0.04 if x < 0 else x - 0.04, y, 0.2), "iron", 8, rot=(0, math.pi / 2, 0))
    b.blob(0.42, (0, 0, 0.92), "rock_dark", squash=(1.05, 1.4, 0.5), rough=0.4, subdiv=1)
    b.cyl(0.1, 0.02, 0.3, (0.15, 0.2, 1.05), "ore", 6, emit="ore_glow")


@asset("timber_support", "mine", ["mine", "structure"], footprint=(2, 1))
def timber_support(b):
    b.shade_range = (0.0, 3.6)
    for x in (-1.7, 1.7):
        b.cyl(0.2, 0.17, 3.3, (x, 0, 0), "wood_dark", 6)
        b.box((0.14, 0.14, 1.3), (x * 0.74, 0, 2.35), "wood", rot=(0, 0.75 if x < 0 else -0.75, 0))
    b.box((4.0, 0.36, 0.34), (0, 0, 3.2), "wood_dark")


@asset("plank_walkway", "mine", ["mine", "detail"])
def plank_walkway(b):
    b.shade_range = (0.0, 0.2)
    for i in range(5):
        b.box((0.36, 2.0 + b.rng.uniform(-0.12, 0.12), 0.07), (-0.8 + i * 0.4, b.rng.uniform(-0.05, 0.05), 0.04), "plank" if i % 2 else "wood", rot=(0, 0, b.rng.uniform(-0.03, 0.03)))
    for y in (-0.7, 0.7):
        b.box((2.0, 0.14, 0.06), (0, y, 0), "wood_dark")


@asset("torch_stand", "mine", ["mine", "light"], collision=("cylinder", 0.15, 1.6),
       light={"color": EMIT["fire"][0], "energy": 2.2, "range": 8.0, "height": 1.9})
def torch_stand(b):
    b.shade_range = (0.0, 1.9)
    b.cyl(0.07, 0.06, 1.6, (0, 0, 0), "wood_dark", 6)
    b.cyl(0.1, 0.2, 0.22, (0, 0, 1.55), "iron", 7)
    b.cyl(0.17, 0.02, 0.5, (0, 0, 1.7), "fire", 6, emit="fire")
    b.cyl(0.09, 0.02, 0.36, (0.02, 0, 1.7), "fire_core", 5, emit="fire_core")
    for angle in (0, 2.1, 4.2):
        b.cyl(0.04, 0.03, 0.5, (0, 0, 0.02), "wood_dark", 4, rot=(0, 1.15, angle))


def _crystals(b, scale, count):
    b.shade_range = (0.0, 2.6 * scale)
    b.blob(0.6 * scale, (0, 0, 0.1 * scale), "cave", squash=(1.3, 1.2, 0.45), rough=0.3, subdiv=1)
    for i in range(count):
        angle = b.rng.random() * 6.28
        dist = 0.0 if i == 0 else b.rng.uniform(0.25, 0.6) * scale
        h = scale * (2.4 if i == 0 else b.rng.uniform(0.8, 1.7))
        r = scale * (0.3 if i == 0 else b.rng.uniform(0.13, 0.22))
        tilt = 0.0 if i == 0 else b.rng.uniform(0.2, 0.55)
        pos = (math.cos(angle) * dist, math.sin(angle) * dist, 0.1 * scale)
        b.cyl(r, r * 0.9, h * 0.8, pos, "crystal", 6, rot=(tilt * math.sin(angle), -tilt * math.cos(angle), angle), emit="crystal")
        top = Matrix.Rotation(angle, 4, "Z") @ Matrix.Rotation(-tilt * math.cos(angle), 4, "Y") @ Matrix.Rotation(tilt * math.sin(angle), 4, "X") @ Vector((0, 0, h * 0.8))
        b.cyl(r * 0.9, 0.01, h * 0.2, (pos[0] + top.x, pos[1] + top.y, pos[2] + top.z), "crystal", 6,
              rot=(tilt * math.sin(angle), -tilt * math.cos(angle), angle), emit="crystal")


@asset("crystal_cluster_a", "mine", ["mine", "crystal", "light"], collision=("cylinder", 0.7, 2.2), seed=41,
       light={"color": EMIT["crystal"][0], "energy": 2.0, "range": 9.0, "height": 1.4})
def crystal_cluster_a(b):
    _crystals(b, 1.0, 6)


@asset("crystal_cluster_b", "mine", ["mine", "crystal", "light"], seed=42,
       light={"color": EMIT["crystal"][0], "energy": 1.0, "range": 5.0, "height": 0.6})
def crystal_cluster_b(b):
    _crystals(b, 0.45, 5)


@asset("stalagmites", "mine", ["mine", "rock"], collision=("cylinder", 0.5, 1.8), seed=43)
def stalagmites(b):
    b.shade_range = (0.0, 2.2)
    for x, y, h, r in ((0, 0, 2.1, 0.42), (0.5, 0.25, 1.2, 0.3), (-0.4, 0.35, 0.9, 0.26), (0.1, -0.5, 0.7, 0.22)):
        b.cyl(r, 0.03, h, (x, y, 0), "cave" if h > 1 else "cave_dark", 6, rot=(b.rng.uniform(-0.08, 0.08), b.rng.uniform(-0.08, 0.08), b.rng.random()))


@asset("cave_rock_a", "mine", ["mine", "rock"], collision=("cylinder", 1.7, 3.0), footprint=(2, 2), seed=44)
def cave_rock_a(b):
    _boulder(b, 2.1, "cave", "cave_dark", 4)


@asset("cave_rock_b", "mine", ["mine", "rock"], collision=("cylinder", 1.0, 2.0), seed=45)
def cave_rock_b(b):
    _boulder(b, 1.25, "cave_light", "cave", 3)


@asset("stone_pillar", "mine", ["dungeon", "structure"], collision=("cylinder", 0.55, 4.0))
def stone_pillar(b):
    b.shade_range = (0.0, 4.4)
    b.box((1.2, 1.2, 0.35), (0, 0, 0), "stone_dark")
    b.cyl(0.46, 0.4, 3.5, (0, 0, 0.35), "stone", 8)
    b.box((1.1, 1.1, 0.3), (0, 0, 3.85), "stone_dark")
    for z in (1.2, 2.5):
        b.cyl(0.47, 0.47, 0.08, (0, 0, z), "stone_dark", 8)
    b.box((0.08, 0.02, 0.9), (0, -0.44, 1.5), "rune", emit="rune")


@asset("broken_pillar", "mine", ["dungeon", "structure"], collision=("cylinder", 0.55, 1.4), seed=46)
def broken_pillar(b):
    b.shade_range = (0.0, 1.6)
    b.box((1.2, 1.2, 0.35), (0, 0, 0), "stone_dark")
    b.cyl(0.46, 0.42, 1.1, (0, 0, 0.35), "stone", 8, rot=(0.0, 0.0, 0.2))
    b.cyl(0.42, 0.4, 1.2, (1.1, 0.4, 0.42), "stone", 8, rot=(0, 1.57, 0.6))
    b.blob(0.3, (-0.7, -0.6, 0.15), "stone_dark", subdiv=1)


@asset("brazier", "mine", ["dungeon", "light"], collision=("cylinder", 0.4, 1.2),
       light={"color": EMIT["fire"][0], "energy": 2.6, "range": 9.0, "height": 1.6})
def brazier(b):
    b.shade_range = (0.0, 1.4)
    b.cyl(0.3, 0.16, 0.9, (0, 0, 0), "stone_dark", 6)
    b.cyl(0.25, 0.5, 0.3, (0, 0, 0.9), "iron", 8)
    b.cyl(0.36, 0.02, 0.7, (0, 0, 1.12), "fire", 6, emit="fire")
    b.cyl(0.2, 0.02, 0.5, (0.04, 0.03, 1.12), "fire_core", 5, emit="fire_core")


# -------------------------------------------------------------------- export
def export(asset_id, entry):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    builder = Builder(entry["seed"])
    entry["build"](builder)
    obj = builder.finish(asset_id)
    directory = os.path.join(OUT, "models", entry["group"])
    os.makedirs(directory, exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    filepath = os.path.join(directory, asset_id + ".glb")
    bpy.ops.export_scene.gltf(filepath=filepath, export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_animations=False)
    size = obj.dimensions
    return {"id": asset_id, "group": entry["group"], "tags": entry["tags"], "collision": entry["collision"],
            "light": entry["light"], "footprint": list(entry["footprint"]),
            "glb": "res://art/environments/kit/models/%s/%s.glb" % (entry["group"], asset_id),
            "size": [round(size.x, 3), round(size.z, 3), round(size.y, 3)], "triangles": sum(len(p.vertices) - 2 for p in obj.data.polygons)}


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--only", default="")
    args = parser.parse_args(argv)
    wanted = [name for name in args.only.split(",") if name]
    manifest_path = os.path.join(OUT, "kit_manifest.json")
    manifest = {}
    if wanted and os.path.exists(manifest_path):
        manifest = {item["id"]: item for item in json.load(open(manifest_path))["assets"]}
    for asset_id, entry in ASSETS.items():
        if wanted and asset_id not in wanted:
            continue
        manifest[asset_id] = export(asset_id, entry)
        print("built", asset_id, manifest[asset_id]["size"], manifest[asset_id]["triangles"], "tris")
    os.makedirs(OUT, exist_ok=True)
    with open(manifest_path, "w") as handle:
        json.dump({"assets": [manifest[key] for key in sorted(manifest)]}, handle, indent=1)
    print("wrote", manifest_path)


if __name__ == "__main__":
    main()

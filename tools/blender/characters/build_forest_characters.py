"""Rigs, skins and animates the ten forest_v1 characters.

    blender --background --python tools/blender/characters/build_forest_characters.py [-- name ...]

Inputs (never modified):  art/characters/forest_v1/source/models/<name>.glb  (static, unwelded)
Outputs:                  art/characters/forest_v1/<name>.glb                (skinned + animations)
                          art/characters/forest_v1/rig_report.json           (measured joints, part -> bone)

The source meshes are assembled from separate lofted parts (arm tubes, boots,
torso, belts, weapons ...). That structure is used directly:
  * big limb / trunk parts get per-vertex weights that blend along their bone chain;
  * every other part follows one bone rigidly (armour, belts, quivers, weapons),
    which avoids the stretching that distance-based skinning gives on such meshes.
Joint positions are measured from the parts, so the same code rigs every
humanoid; the two wolves share a quadruped rig; the dryad combines the
quadruped lower body with the humanoid upper body and reuses both pose sets.

Humanoid bone names match the existing project rig (see
build_character_animations.py), whose pose helpers and base poses are reused.
"""

import importlib.util
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", "..", ".."))
SOURCE = os.path.join(ROOT, "art/characters/forest_v1/source/models")
OUTPUT = os.path.join(ROOT, "art/characters/forest_v1")
FPS = 24

_spec = importlib.util.spec_from_file_location("base_rig", os.path.join(HERE, "build_character_animations.py"))
base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(base)
sides, mirror = base.sides, base.mirror
AXES = base.AXES

sys.path.insert(0, HERE)
import forest_poses as poses  # noqa: E402  (pose tables live in their own file)

CHARACTERS = {
    "webweaver_ranger": ("human", "archer"),
    "tide_ranger": ("human", "archer"),
    "pact_arbalest": ("human", "archer"),
    "gloom_stalker": ("human", "archer"),
    "deathknell_inquisitor": ("human", "caster"),
    "bandit_raider": ("human", "melee"),
    "bandit_archer": ("human", "archer"),
    "timber_wolf": ("wolf", "wolf"),
    "wolf_alpha": ("wolf", "wolf"),
    "dryad": ("dryad", "dryad"),
}


# ------------------------------------------------------------------ mesh prep
def load_mesh(name):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=os.path.join(SOURCE, name + ".glb"))
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    obj.name = name
    # Repair: the source is a triangle soup (three unique vertices per face).
    # Welding gives connected parts, smooth normals and a 6x smaller vertex count.
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(obj.data)
    bm.free()
    for polygon in obj.data.polygons:
        polygon.use_smooth = True
    obj.data.set_sharp_from_angle(angle=math.radians(55.0))
    return obj


class Part:
    def __init__(self, index, vertices, points):
        self.index = index
        self.v = np.array(vertices)
        self.p = points[self.v]
        self.lo = self.p.min(0)
        self.hi = self.p.max(0)
        self.c = self.p.mean(0)
        self.n = len(vertices)
        self.size = self.hi - self.lo
        # +1 = character's left (+X), -1 = right, 0 = crosses the middle
        self.side = 1 if self.lo[0] > -0.02 and self.c[0] > 0.04 else (-1 if self.hi[0] < 0.02 and self.c[0] < -0.04 else 0)

    def slice_centre(self, axis, low, high):
        mask = (self.p[:, axis] >= low) & (self.p[:, axis] <= high)
        return self.p[mask].mean(0) if mask.any() else self.c

    def describe(self):
        return "n=%d lo=%s hi=%s" % (self.n, np.round(self.lo, 2).tolist(), np.round(self.hi, 2).tolist())


def split_parts(obj):
    mesh = obj.data
    points = np.array([v.co[:] for v in mesh.vertices])
    parent = list(range(len(points)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for edge in mesh.edges:
        a, b = find(edge.vertices[0]), find(edge.vertices[1])
        if a != b:
            parent[a] = b
    groups = {}
    for index in range(len(points)):
        groups.setdefault(find(index), []).append(index)
    parts = [Part(i, verts, points) for i, verts in enumerate(sorted(groups.values(), key=len, reverse=True))]
    return points, parts


def smooth(value, low, high):
    t = np.clip((value - low) / max(high - low, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def segment_distance(point, a, b):
    ab = b - a
    t = np.clip(np.dot(point - a, ab) / max(float(np.dot(ab, ab)), 1e-9), 0.0, 1.0)
    return float(np.linalg.norm(point - (a + t * ab)))


def sgn(side):
    return ".L" if side > 0 else ".R"


# ------------------------------------------------------------------ armature
def build_armature(name, joints, parents):
    data = bpy.data.armatures.new(name)
    armature = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for bone_name, (head, tail) in joints.items():
        bone = data.edit_bones.new(bone_name)
        bone.head, bone.tail = Vector(head), Vector(tail)
        if (bone.tail - bone.head).length < 0.02:
            bone.tail = bone.head + Vector((0, 0, 0.05))
        stem = bone_name[:-2] + ".L" if bone_name[-2:] in (".L", ".R") else bone_name
        roll = base.ROLL_Z.get(stem, (0, -1, 0))
        bone.align_roll(Vector((roll[0] * (-1 if bone_name.endswith(".R") else 1), roll[1], roll[2])))
    for bone_name, parent_name in parents.items():
        if bone_name in data.edit_bones and parent_name in data.edit_bones:
            data.edit_bones[bone_name].parent = data.edit_bones[parent_name]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def apply_weights(obj, armature, weights, points):
    names = [name for name in weights if weights[name].any()]
    matrix = np.stack([weights[name] for name in names], axis=1)
    total = matrix.sum(axis=1, keepdims=True)
    missing = np.nonzero(total[:, 0] <= 1e-9)[0]
    if len(missing):
        raise RuntimeError("%d vertices without weights" % len(missing))
    matrix /= total
    # Light smoothing along edges (parts are separate, so it never crosses them).
    edges = np.array([edge.vertices[:] for edge in obj.data.edges])
    degree = np.zeros(len(points))
    np.add.at(degree, edges[:, 0], 1.0)
    np.add.at(degree, edges[:, 1], 1.0)
    for _ in range(2):
        neighbours = np.zeros_like(matrix)
        np.add.at(neighbours, edges[:, 0], matrix[edges[:, 1]])
        np.add.at(neighbours, edges[:, 1], matrix[edges[:, 0]])
        matrix = 0.6 * matrix + 0.4 * neighbours / np.maximum(degree, 1.0)[:, None]
    order = np.argsort(matrix, axis=1)[:, :-4]
    np.put_along_axis(matrix, order, 0.0, axis=1)
    matrix /= np.maximum(matrix.sum(axis=1, keepdims=True), 1e-9)
    for column, bone_name in enumerate(names):
        group = obj.vertex_groups.new(name=bone_name)
        for index in np.nonzero(matrix[:, column] > 0.005)[0]:
            group.add([int(index)], float(matrix[index, column]), "REPLACE")
    modifier = obj.modifiers.new("Armature", "ARMATURE")
    modifier.object = armature
    obj.parent = armature


class Skin:
    def __init__(self, points, joints):
        self.points = points
        self.joints = joints
        self.weights = {name: np.zeros(len(points)) for name in joints if name != "root"}
        self.report = []

    def rigid(self, part, bone, note=""):
        self.weights[bone][part.v] = 1.0
        self.report.append("%-14s <- %s %s" % (bone, part.describe(), note))

    def add(self, part, bone, values):
        self.weights[bone][part.v] += values

    def nearest(self, part, bones):
        centre = part.c
        return min(bones, key=lambda b: segment_distance(centre, np.array(self.joints[b][0]), np.array(self.joints[b][1])))

    def chain(self, part, bones, axis_points, blend, note="", scale=1.0):
        """Blends a part along a polyline of joints: bones[i] owns axis_points[i] -> [i + 1]."""
        pts = [np.array(p, dtype=float) for p in axis_points]
        lengths = [np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1)]
        # arc-length parameter of every vertex (closest point on the polyline)
        best = np.full(part.n, np.inf)
        param = np.zeros(part.n)
        start = 0.0
        for i, length in enumerate(lengths):
            ab = pts[i + 1] - pts[i]
            t = ((part.p - pts[i]) @ ab) / max(float(ab @ ab), 1e-9)
            if i > 0:
                t = np.maximum(t, 0.0)
            if i < len(lengths) - 1:
                t = np.minimum(t, 1.0)
            closest = pts[i] + np.clip(t, 0.0, 1.0)[:, None] * ab
            distance = np.linalg.norm(part.p - closest, axis=1)
            better = distance < best
            best[better] = distance[better]
            param[better] = start + t[better] * length
            start += length
        borders = np.cumsum(lengths)[:-1]
        previous = np.ones(part.n)
        for i, bone in enumerate(bones):
            if i < len(borders):
                leaving = smooth(param, borders[i] - blend, borders[i] + blend)
            else:
                leaving = np.zeros(part.n)
            self.weights[bone][part.v] += previous * (1.0 - leaving) * scale
            previous = previous * leaving
        self.report.append("%-14s <- %s %s" % ("/".join(bones), part.describe(), note))


# ------------------------------------------------------------------ humanoid
HUMAN_PARENTS = {
    "pelvis": "root", "spine": "pelvis", "chest": "spine", "neck": "chest", "head": "neck",
    "clavicle.L": "chest", "upper_arm.L": "clavicle.L", "forearm.L": "upper_arm.L", "hand.L": "forearm.L", "weapon.L": "hand.L",
    "clavicle.R": "chest", "upper_arm.R": "clavicle.R", "forearm.R": "upper_arm.R", "hand.R": "forearm.R", "weapon.R": "hand.R",
    "thigh.L": "pelvis", "shin.L": "thigh.L", "foot.L": "shin.L",
    "thigh.R": "pelvis", "shin.R": "thigh.R", "foot.R": "shin.R",
}


def find_arm_tubes(parts, z_floor):
    """The two long tubes hanging beside the trunk (shoulder to wrist)."""
    tubes = {}
    for side in (1, -1):
        candidates = [p for p in parts if p.side == side and p.size[2] > 0.5 and p.size[0] < 0.4 and p.size[1] < 0.25
                      and p.lo[2] > z_floor and p.n >= 200]
        tubes[side] = max(candidates, key=lambda p: abs(p.c[0]))    # the outermost one; braids and capes sit closer in
    return tubes


def measure_upper_body(parts, tubes, base_z, top_z, joints, trunk_y):
    """Trunk, head and arm joints for a torso that starts at base_z."""
    shoulder = {s: tubes[s].slice_centre(2, tubes[s].hi[2] - 0.07, tubes[s].hi[2]) for s in tubes}
    shoulder_z = float(np.mean([shoulder[s][2] for s in shoulder]))
    span = shoulder_z - base_z
    neck_z = shoulder_z + 0.035
    head_z = neck_z + 0.085
    joints["pelvis"] = ((0, trunk_y, base_z), (0, trunk_y, base_z + 0.22 * span))
    joints["spine"] = ((0, trunk_y, base_z + 0.22 * span), (0, trunk_y, base_z + 0.55 * span))
    joints["chest"] = ((0, trunk_y, base_z + 0.55 * span), (0, trunk_y, neck_z))
    joints["neck"] = ((0, trunk_y, neck_z), (0, trunk_y - 0.01, head_z))
    joints["head"] = ((0, trunk_y - 0.01, head_z), (0, trunk_y - 0.01, top_z))
    for side, tube in tubes.items():
        s = sgn(side)
        top = shoulder[side].copy()
        top[2] = tube.hi[2] - 0.05
        # The tube ends at the fingertips; the wrist sits a hand length above its lower end.
        hand_end = tube.slice_centre(2, tube.lo[2], tube.lo[2] + 0.04)
        wrist = tube.slice_centre(2, tube.lo[2] + 0.11, tube.lo[2] + 0.17)
        middle_z = 0.5 * (top[2] + wrist[2]) + 0.01
        elbow = tube.slice_centre(2, middle_z - 0.04, middle_z + 0.04)
        joints["clavicle" + s] = ((0.03 * side, trunk_y, top[2]), tuple(top))
        joints["upper_arm" + s] = (tuple(top), tuple(elbow))
        joints["forearm" + s] = (tuple(elbow), tuple(wrist))
        joints["hand" + s] = (tuple(wrist), tuple(hand_end))
        joints["weapon" + s] = (tuple(hand_end), tuple(hand_end + np.array([0.0, -0.12, 0.0])))
    return shoulder_z, neck_z, head_z


def skin_upper_body(skin, parts, tubes, used, base_z, neck_z, head_z, trunk_y, report_prefix=""):
    """Weights for everything above base_z: arms, trunk, head, gear, weapons."""
    joints = skin.joints
    for side, tube in tubes.items():
        s = sgn(side)
        skin.chain(tube, ["upper_arm" + s, "forearm" + s, "hand" + s],
                   [joints["upper_arm" + s][0], joints["forearm" + s][0], joints["hand" + s][0], joints["hand" + s][1]], 0.07, "arm tube")
        used.add(tube.index)
    held_size = {}
    upper = [p for p in parts if p.index not in used and p.c[2] > base_z - 0.02 and abs(p.c[1] - trunk_y) < 0.45]
    centre_parts = [p for p in upper if p.side == 0]
    # Trunk tube: the tallest part around the spine that reaches the shoulders.
    trunk = [p for p in centre_parts if p.size[2] > 0.45 and p.hi[2] > neck_z - 0.12 and p.lo[2] < neck_z - 0.4 and p.size[0] < 0.75]
    for part in trunk:
        skin.chain(part, ["pelvis", "spine", "chest", "neck"],
                   [joints["pelvis"][0], joints["spine"][0], joints["chest"][0], joints["neck"][0], joints["neck"][1]], 0.06, "trunk tube")
        used.add(part.index)
    for part in upper:
        if part.index in used:
            continue
        used.add(part.index)
        off_centre_back = part.c[1] - trunk_y > 0.1 and abs(part.c[0]) > 0.12
        head_level = part.c[2] > head_z - 0.03 or (part.side == 0 and part.lo[2] > neck_z - 0.12 and part.hi[2] > head_z + 0.12)
        if head_level and not off_centre_back:
            skin.rigid(part, "head", "head")
            continue
        if part.side == 0:
            # Back gear (quivers, straps) and chest gear stay with the chest; belts follow the nearest trunk bone.
            if part.c[1] - trunk_y > 0.07 and part.c[2] > joints["spine"][0][2]:
                skin.rigid(part, "chest", "back gear")
            else:
                skin.rigid(part, skin.nearest(part, ["pelvis", "spine", "chest"]), "trunk gear")
            continue
        s = sgn(part.side)
        wrist = np.array(joints["hand" + s][0])
        shoulder = np.array(joints["upper_arm" + s][0])
        reach = max(abs(part.lo[0]), abs(part.hi[0]))
        tall_and_thin = part.size[2] > 0.45 and part.size[0] < 0.22 and part.lo[2] < wrist[2] + 0.25 and abs(part.c[0]) > abs(wrist[0]) - 0.08
        if reach > abs(wrist[0]) + 0.075 or tall_and_thin:
            skin.rigid(part, "weapon" + s, "held item")
            if part.n > held_size.get(s, 0):
                # Pivot the weapon bone on the weapon itself, at palm height, so it stays in the hand when it is re-aimed.
                held_size[s] = part.n
                palm = 0.5 * (wrist + np.array(joints["hand" + s][1]))
                grip = palm
                joints["weapon" + s] = (tuple(grip), tuple(grip + np.array([0.0, -0.12, 0.0])))
            continue
        if off_centre_back or (part.size[2] > 0.6 and part.c[2] > joints["spine"][0][2]):
            skin.rigid(part, "chest", "cape / back gear")
            continue
        if part.n < 60 and part.c[2] < wrist[2] + 0.02 and abs(part.c[0] - wrist[0]) < 0.1:
            skin.rigid(part, "hand" + s, "fingers")
            continue
        arm_bones = ["upper_arm" + s, "forearm" + s, "hand" + s]
        arm_distance = min(segment_distance(part.c, np.array(joints[b][0]), np.array(joints[b][1])) for b in arm_bones)
        if part.c[1] - trunk_y > 0.08 and arm_distance > 0.1:
            skin.rigid(part, "chest", "back gear")
        elif arm_distance < 0.11 and abs(part.c[0]) > abs(shoulder[0]) - 0.1:
            bone = skin.nearest(part, arm_bones)
            if bone.startswith("upper_arm") and part.c[2] > shoulder[2] - 0.13:
                # Pauldrons: half with the shoulder girdle so they do not swing into the head.
                skin.add(part, "clavicle" + s, 0.55)
                skin.add(part, bone, 0.45)
                skin.report.append("%-14s <- %s pauldron" % ("clavicle/arm" + s, part.describe()))
            else:
                skin.rigid(part, bone, "arm gear")
        else:
            skin.rigid(part, skin.nearest(part, ["pelvis", "spine", "chest"]), "side gear")


def rig_human(obj, style):
    points, parts = split_parts(obj)
    height = float(points[:, 2].max())
    joints = {"root": ((0, 0, 0), (0, 0, 0.2))}
    tubes = find_arm_tubes(parts, 0.35 * height)
    boots = {}
    for side in (1, -1):
        boots[side] = max([p for p in parts if p.side == side and p.lo[2] < 0.03 and 0.3 < p.hi[2] < 0.36 * height and p.n > 150], key=lambda p: p.n)
    hip_z = 0.505 * height
    shoulder_z, neck_z, head_z = measure_upper_body(parts, tubes, hip_z, height, joints, 0.0)
    knee_z = {}
    for side, boot in boots.items():
        s = sgn(side)
        knee = boot.slice_centre(2, boot.hi[2] - 0.05, boot.hi[2])
        knee[2] = 0.275 * height
        ankle = boot.slice_centre(2, 0.07, 0.13)
        ankle[1] = knee[1] + 0.02
        hip = np.array([knee[0] * 0.82, 0.0, hip_z - 0.02])
        joints["thigh" + s] = (tuple(hip), tuple(knee))
        joints["shin" + s] = (tuple(knee), tuple(ankle))
        joints["foot" + s] = (tuple(ankle), (ankle[0], boot.lo[1] + 0.02, 0.02))
        knee_z[side] = knee[2]
    skin = Skin(points, joints)
    used = set()
    for side, boot in boots.items():
        s = sgn(side)
        ankle = np.array(joints["foot" + s][0])
        toe = smooth(-(boot.p[:, 1] - ankle[1]), 0.05, 0.12) * smooth(-boot.p[:, 2], -(ankle[2] + 0.1), -(ankle[2] + 0.03))
        foot = np.maximum(1.0 - smooth(boot.p[:, 2], ankle[2] - 0.03, ankle[2] + 0.05), toe)
        skin.add(boot, "foot" + s, foot)
        skin.add(boot, "shin" + s, 1.0 - foot)
        skin.report.append("%-14s <- %s boot" % ("shin/foot" + s, boot.describe()))
        used.add(boot.index)
    def leg_share(part, amount):
        """Per-vertex share that follows the legs (by side, thigh above the knee, shin below)."""
        z, x = part.p[:, 2], part.p[:, 0]
        left = smooth(x, -0.035, 0.035)
        below_hip = (1.0 - smooth(z, hip_z - 0.10, hip_z + 0.05)) * amount
        shin_share = 1.0 - smooth(z, knee_z[1] - 0.05, knee_z[1] + 0.05)
        for side, share in ((1, left), (-1, 1.0 - left)):
            skin.add(part, "thigh" + sgn(side), below_hip * share * (1.0 - shin_share))
            skin.add(part, "shin" + sgn(side), below_hip * share * shin_share)
        return below_hip

    # Lower-body parts that cross the middle: trousers, skirts, coat tails and long robes.
    for part in parts:
        if part.index in used or part.side != 0 or part.lo[2] > hip_z - 0.12:
            continue
        if part.hi[2] > 0.72 * height:
            # A robe from the shoulders to the shins: trunk chain above, legs below.
            legs = leg_share(part, 0.6)
            skin.chain(part, ["pelvis", "spine", "chest", "neck"],
                       [joints["pelvis"][0], joints["spine"][0], joints["chest"][0], joints["neck"][0], joints["neck"][1]], 0.06, "robe", 1.0 - legs)
            used.add(part.index)
            continue
        is_skirt = part.size[1] > 0.28 or part.size[0] > 2.3 * abs(joints["thigh.L"][0][0]) + 0.3
        legs = leg_share(part, 0.6 if is_skirt else 1.0)
        skin.add(part, "pelvis", 1.0 - legs)
        skin.report.append("%-14s <- %s %s" % ("pelvis/legs", part.describe(), "skirt" if is_skirt else "trousers"))
        used.add(part.index)
    # Leg gear below the hips (guards, coat panels, straps, boot rings).
    for part in parts:
        if part.index in used or part.side == 0 or part.c[2] > hip_z + 0.08:
            continue
        s = sgn(part.side)
        tube = tubes[part.side]
        leg_bones = ["thigh" + s, "shin" + s, "foot" + s]
        leg_distance = min(segment_distance(part.c, np.array(joints[b][0]), np.array(joints[b][1])) for b in leg_bones)
        beside_arm = abs(part.c[0]) > abs(tube.c[0]) - 0.07
        if (beside_arm and part.c[2] > tube.lo[2] - 0.12) or leg_distance > 0.16 or (beside_arm and part.size[2] > 0.45):
            continue    # hands, fingers and held items are handled with the upper body
        if part.size[2] > 0.3:
            legs = leg_share(part, 0.85)
            skin.add(part, "pelvis", 1.0 - legs)
            skin.report.append("%-14s <- %s leg panel" % ("pelvis/leg" + s, part.describe()))
        else:
            skin.rigid(part, skin.nearest(part, leg_bones), "leg gear")
        used.add(part.index)
    skin_upper_body(skin, [p for p in parts if p.index not in used], tubes, used, -1.0, neck_z, head_z, 0.0)
    return joints, HUMAN_PARENTS, skin


# ------------------------------------------------------------------ quadruped
QUAD_PARENTS = {
    "q_hips": "root", "q_spine": "q_hips", "q_chest": "q_spine", "q_neck": "q_chest", "q_head": "q_neck",
    "tail": "q_hips", "tail_tip": "tail",
}
for _leg, _parent in (("front", "q_chest"), ("hind", "q_hips")):
    for _s in (".L", ".R"):
        QUAD_PARENTS["%s_upper%s" % (_leg, _s)] = _parent
        QUAD_PARENTS["%s_lower%s" % (_leg, _s)] = "%s_upper%s" % (_leg, _s)
        QUAD_PARENTS["%s_paw%s" % (_leg, _s)] = "%s_lower%s" % (_leg, _s)


def measure_quadruped(parts, joints):
    legs = [p for p in parts if p.side != 0 and p.lo[2] < 0.12 and p.size[2] > 0.4 and p.n >= 100]
    body = max([p for p in parts if p.side == 0], key=lambda p: p.size[1])
    leg_map = {}
    for part in legs:
        leg_map[("front" if part.c[1] < body.c[1] else "hind", part.side)] = part
    front_y = float(np.mean([leg_map[("front", s)].slice_centre(2, leg_map[("front", s)].hi[2] - 0.06, 9)[1] for s in (1, -1)]))
    hind_y = float(np.mean([leg_map[("hind", s)].slice_centre(2, leg_map[("hind", s)].hi[2] - 0.06, 9)[1] for s in (1, -1)]))

    def spine_point(y):
        centre = body.slice_centre(1, y - 0.06, y + 0.06)
        return np.array([0.0, y, centre[2] + 0.04])

    hips, chest_end = spine_point(hind_y), spine_point(front_y - 0.02)
    third = (chest_end - hips) / 3.0
    joints["root"] = ((0, 0, 0), (0, 0, 0.2))
    joints["q_hips"] = (tuple(hips), tuple(hips + third))
    joints["q_spine"] = (tuple(hips + third), tuple(hips + 2 * third))
    joints["q_chest"] = (tuple(hips + 2 * third), tuple(chest_end))
    for (leg, side), part in leg_map.items():
        s = sgn(side)
        top = part.slice_centre(2, part.hi[2] - 0.06, 9)
        mid_z = 0.5 * (part.hi[2] + part.lo[2]) + 0.02
        knee = part.slice_centre(2, mid_z - 0.04, mid_z + 0.04)
        ankle = part.slice_centre(2, part.lo[2], part.lo[2] + 0.06)
        joints["%s_upper%s" % (leg, s)] = (tuple(top), tuple(knee))
        joints["%s_lower%s" % (leg, s)] = (tuple(knee), tuple(ankle))
        joints["%s_paw%s" % (leg, s)] = (tuple(ankle), (ankle[0], ankle[1] - 0.06, 0.01))
    return body, leg_map


def skin_quadruped_body(skin, body, leg_map, used):
    joints = skin.joints
    skin.chain(body, ["q_hips", "q_spine", "q_chest"],
               [joints["q_hips"][0], joints["q_spine"][0], joints["q_chest"][0], joints["q_chest"][1]], 0.12, "barrel")
    used.add(body.index)
    for (leg, side), part in leg_map.items():
        s = sgn(side)
        names = ["%s_upper%s" % (leg, s), "%s_lower%s" % (leg, s), "%s_paw%s" % (leg, s)]
        skin.chain(part, names, [joints[names[0]][0], joints[names[1]][0], joints[names[2]][0], joints[names[2]][1]], 0.06, "leg")
        used.add(part.index)


def rig_wolf(obj, style):
    points, parts = split_parts(obj)
    joints = {}
    body, leg_map = measure_quadruped(parts, joints)
    centre = [p for p in parts if p.side == 0 and p.index != body.index and p.n >= 100]
    head = min([p for p in centre if p.size[1] > 0.3], key=lambda p: p.lo[1])
    tail = max(centre, key=lambda p: p.hi[1])
    neck_base = head.slice_centre(1, head.hi[1] - 0.08, 9)
    snout = head.slice_centre(1, -9, head.lo[1] + 0.05)
    skull = head.slice_centre(1, head.lo[1] + 0.45 * head.size[1], head.lo[1] + 0.6 * head.size[1])
    neck_base[0] = snout[0] = skull[0] = 0.0
    joints["q_neck"] = (tuple(neck_base), tuple(skull))
    joints["q_head"] = (tuple(skull), tuple(snout))
    tail_base = tail.slice_centre(2, tail.hi[2] - 0.08, 9)
    tail_tip = tail.slice_centre(2, -9, tail.lo[2] + 0.08)
    tail_mid = 0.5 * (tail_base + tail_tip)
    joints["tail"] = (tuple(tail_base), tuple(tail_mid))
    joints["tail_tip"] = (tuple(tail_mid), tuple(tail_tip))
    skin = Skin(points, joints)
    used = set()
    skin_quadruped_body(skin, body, leg_map, used)
    skin.chain(head, ["q_neck", "q_head"], [joints["q_neck"][0], joints["q_head"][0], joints["q_head"][1]], 0.08, "neck and head")
    skin.chain(tail, ["tail", "tail_tip"], [joints["tail"][0], joints["tail_tip"][0], joints["tail_tip"][1]], 0.08, "tail")
    used.update((head.index, tail.index))
    bones = [b for b in joints if b != "root"]
    front_of_skull = joints["q_head"][0][1]
    for part in parts:
        if part.index in used:
            continue
        if part.c[1] < front_of_skull + 0.03 or (part.c[2] > joints["q_head"][0][2] + 0.05 and part.c[1] < joints["q_neck"][0][1] - 0.05):
            skin.rigid(part, "q_head", "head detail")
        else:
            skin.rigid(part, skin.nearest(part, bones), "fur / detail")
    return joints, QUAD_PARENTS, skin


def rig_dryad(obj, style):
    points, parts = split_parts(obj)
    height = float(points[:, 2].max())
    joints = {}
    body, leg_map = measure_quadruped(parts, joints)
    back_z = body.hi[2]
    tubes = find_arm_tubes(parts, back_z - 0.1)
    trunk_y = float(np.mean([tubes[s].c[1] for s in tubes]))
    shoulder_z, neck_z, head_z = measure_upper_body(parts, tubes, back_z + 0.02, height, joints, trunk_y)
    skin = Skin(points, joints)
    used = set()
    skin_quadruped_body(skin, body, leg_map, used)
    quad_bones = [b for b in joints if b.startswith(("q_", "front_", "hind_"))]
    lower = [p for p in parts if p.index not in used and (p.c[2] < back_z + 0.03 or abs(p.c[1] - trunk_y) > 0.45)]
    upper = [p for p in parts if p.index not in used and p not in lower]
    for part in lower:
        # A staff that reaches from the ground to the shoulders is held, not part of the deer body.
        if part.side != 0 and part.size[2] > 0.9 and part.size[0] < 0.25:
            upper.append(part)
            continue
        used.add(part.index)
        skin.rigid(part, skin.nearest(part, quad_bones), "deer body detail")
    skin_upper_body(skin, upper, tubes, used, back_z, neck_z, head_z, trunk_y)
    parents = dict(QUAD_PARENTS)
    parents.update(HUMAN_PARENTS)
    parents["pelvis"] = "q_chest"
    for bone in ("q_neck", "q_head", "tail", "tail_tip", "thigh.L", "shin.L", "foot.L", "thigh.R", "shin.R", "foot.R"):
        parents.pop(bone, None)
    return joints, parents, skin


# ------------------------------------------------------------------ animation
def author_actions(armature, clips):
    bpy.context.view_layer.objects.active = armature
    rest = {bone.name: bone.matrix_local.to_3x3() for bone in armature.data.bones}
    movable = {"root", "pelvis", "q_hips"}
    armature.animation_data_create()
    for name, (loop, keys) in clips.items():
        action = bpy.data.actions.new(name)
        armature.animation_data.action = action
        for frame, pose in keys:
            for pose_bone in armature.pose.bones:
                pose_bone.rotation_mode = "QUATERNION"
                rotation = Quaternion()
                for axis, degrees in pose.get(pose_bone.name, []):
                    rotation = Quaternion(AXES[axis], math.radians(degrees)) @ rotation
                basis = rest[pose_bone.name]
                pose_bone.rotation_quaternion = (basis.inverted() @ rotation.to_matrix() @ basis).to_quaternion()
                pose_bone.location = basis.inverted() @ Vector(pose.get(pose_bone.name + "_loc", (0, 0, 0)))
                pose_bone.keyframe_insert("rotation_quaternion", frame=frame + 1)
                if pose_bone.name in movable:
                    pose_bone.keyframe_insert("location", frame=frame + 1)
        action.use_frame_range = True
        action.frame_start, action.frame_end = 1, keys[-1][0] + 1
        action.use_cyclic = loop
    armature.animation_data.action = None
    for pose_bone in armature.pose.bones:
        pose_bone.rotation_quaternion = Quaternion()
        pose_bone.location = Vector()


def export(name, armature, obj):
    path = os.path.join(OUTPUT, name + ".glb")
    bpy.ops.object.select_all(action="DESELECT")
    for item in (armature, obj):
        item.select_set(True)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_skins=True, export_image_format="AUTO", export_materials="EXPORT",
                              export_optimize_animation_size=False, export_anim_slide_to_zero=True)
    print("exported %s %.2f MB" % (os.path.relpath(path, ROOT), os.path.getsize(path) / 1e6))


def build(name, report):
    kind, style = CHARACTERS[name]
    obj = load_mesh(name)
    joints, parents, skin = {"human": rig_human, "wolf": rig_wolf, "dryad": rig_dryad}[kind](obj, style)
    armature = build_armature("CT_%s_Rig" % name, joints, parents)
    apply_weights(obj, armature, skin.weights, skin.points)
    clips = poses.clips_for(kind, style, name)
    author_actions(armature, clips)
    export(name, armature, obj)
    report[name] = {
        "kind": kind, "style": style, "height": round(float(skin.points[:, 2].max()), 3),
        "vertices": len(skin.points), "triangles": len(obj.data.polygons), "bones": len(joints),
        "animations": list(clips), "joints": {b: [list(np.round(h, 3)), list(np.round(t, 3))] for b, (h, t) in joints.items()},
        "parts": skin.report,
    }


def main():
    names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(CHARACTERS)
    report_path = os.path.join(OUTPUT, "rig_report.json")
    report = json.load(open(report_path)) if os.path.exists(report_path) and names != list(CHARACTERS) else {}
    for name in names:
        build(name, report)
    with open(report_path, "w") as handle:
        json.dump(report, handle, indent=1, ensure_ascii=False, default=float)
    print("FOREST CHARACTERS built=%d" % len(names))


if __name__ == "__main__":
    main()

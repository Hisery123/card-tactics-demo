"""Rigs the enemy model and authors the shared character animation set.

    blender --background --python tools/blender/characters/build_character_animations.py

Inputs (never modified):
    art/characters/bard/bard_base_v01.glb     rigged, has Idle + Walk
    art/characters/enemy/enemy_base_v01.glb   static mesh, no skeleton
Outputs:
    art/characters/bard/bard_animations_v01.glb   armature + Run/Attack/Cast/Hit/Death
    art/characters/enemy/enemy_rigged_v01.glb     same mesh, new skeleton (bard bone
        names), skin weights and Idle/Walk/Run/Attack/Cast/Hit/Death. Exported
        without images; Godot reuses the material of the base GLB.

Animations are written as key poses in character space (X = character's left,
Y = backwards, Z = up; the character faces -Y), then converted to each rig's
bone space, so the same definitions drive any skeleton that uses these bone
names. Replace an action by editing POSES below or by hand-animating in Blender
and exporting an action with the same name.
"""

import math
import os

import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
FPS = 24
AXES = {"x": Vector((1, 0, 0)), "y": Vector((0, 1, 0)), "z": Vector((0, 0, 1))}


def sides(pose):
    """Expands 'name.S' keys into .L / .R, mirroring Y and Z rotations for the right side."""
    out = {}
    for bone, value in pose.items():
        if bone.endswith(".S"):
            out[bone[:-2] + ".L"] = value
            out[bone[:-2] + ".R"] = [(axis, -angle if axis in "yz" else angle) for axis, angle in value]
        else:
            out[bone] = value
    return out


def mirror(pose):
    """Left/right mirror of a pose (for the second half of gait cycles)."""
    out = {}
    for bone, value in pose.items():
        if bone.endswith("_loc"):
            out[bone] = (-value[0], value[1], value[2])
            continue
        name = bone[:-2] + (".R" if bone.endswith(".L") else ".L") if bone[-2:] in (".L", ".R") else bone
        out[name] = [(axis, -angle if axis in "yz" else angle) for axis, angle in value]
    return out


NEUTRAL = {}
RUN_A = {"thigh.L": [("x", -42)], "shin.L": [("x", 22)], "thigh.R": [("x", 28)], "shin.R": [("x", 72)],
         "upper_arm.L": [("x", 38)], "forearm.L": [("x", -70)], "upper_arm.R": [("x", -42)], "forearm.R": [("x", -78)],
         "spine": [("x", 12)], "chest": [("z", -9)], "head": [("x", -8)], "pelvis_loc": (0, 0, -0.035)}
RUN_B = {"thigh.L": [("x", -8)], "shin.L": [("x", 14)], "thigh.R": [("x", -22)], "shin.R": [("x", 88)],
         "upper_arm.L": [("x", 8)], "forearm.L": [("x", -72)], "upper_arm.R": [("x", -8)], "forearm.R": [("x", -72)],
         "spine": [("x", 13)], "head": [("x", -8)], "pelvis_loc": (0, 0, 0.025)}
WALK_A = {"thigh.L": [("x", -24)], "shin.L": [("x", 8)], "thigh.R": [("x", 18)], "shin.R": [("x", 30)],
          "upper_arm.L": [("x", 18)], "forearm.L": [("x", -18)], "upper_arm.R": [("x", -20)], "forearm.R": [("x", -24)],
          "spine": [("x", 4)], "chest": [("z", -5)], "pelvis_loc": (0, 0, -0.015)}
WALK_B = {"thigh.L": [("x", -4)], "shin.L": [("x", 6)], "thigh.R": [("x", -10)], "shin.R": [("x", 48)],
          "upper_arm.L": [("x", 4)], "forearm.L": [("x", -16)], "upper_arm.R": [("x", -4)], "forearm.R": [("x", -16)],
          "spine": [("x", 4)], "pelvis_loc": (0, 0, 0.012)}

# name -> (loop, [(frame, pose), ...])
POSES = {
    "Idle": (True, [(0, NEUTRAL),
                    (24, sides({"chest": [("x", 2.5)], "spine": [("x", 1.0)], "head": [("x", -2.5)], "upper_arm.S": [("y", -3)], "forearm.S": [("x", -4)]})),
                    (48, NEUTRAL)]),
    "Walk": (True, [(0, WALK_A), (6, WALK_B), (12, mirror(WALK_A)), (18, mirror(WALK_B)), (24, WALK_A)]),
    "Run": (True, [(0, RUN_A), (4, RUN_B), (8, mirror(RUN_A)), (12, mirror(RUN_B)), (16, RUN_A)]),
    "Attack": (False, [
        (0, NEUTRAL),
        (5, {"chest": [("z", -28)], "spine": [("x", -6)], "upper_arm.R": [("x", 35), ("y", 65)], "forearm.R": [("x", -75)],
             "upper_arm.L": [("x", -18)], "forearm.L": [("x", -30)], "thigh.R": [("x", 10)], "head": [("z", 14)]}),
        (9, {"chest": [("z", 32)], "spine": [("x", 18)], "upper_arm.R": [("x", -85), ("y", 12)], "forearm.R": [("x", -12)],
             "upper_arm.L": [("x", 20)], "forearm.L": [("x", -40)], "thigh.L": [("x", -18)], "shin.L": [("x", 14)],
             "thigh.R": [("x", 12)], "pelvis_loc": (0, -0.08, -0.05), "head": [("z", -10)]}),
        (13, {"chest": [("z", 22)], "spine": [("x", 12)], "upper_arm.R": [("x", -50), ("y", -8)], "forearm.R": [("x", -35)],
              "thigh.L": [("x", -10)], "pelvis_loc": (0, -0.04, -0.03)}),
        (20, NEUTRAL)]),
    "Cast": (False, [
        (0, NEUTRAL),
        (6, sides({"spine": [("x", -9)], "head": [("x", -8)], "upper_arm.S": [("x", -38), ("y", -28)], "forearm.S": [("x", -95)],
                   "pelvis_loc": (0, 0.03, -0.02)})),
        (11, sides({"spine": [("x", 11)], "chest": [("x", 5)], "upper_arm.S": [("x", -92), ("y", -8)], "forearm.S": [("x", -12)],
                    "thigh.L": [("x", -12)], "pelvis_loc": (0, -0.05, -0.04)})),
        (17, sides({"spine": [("x", 8)], "upper_arm.S": [("x", -80), ("y", -14)], "forearm.S": [("x", -22)], "pelvis_loc": (0, -0.03, -0.03)})),
        (24, NEUTRAL)]),
    "Hit": (False, [
        (0, NEUTRAL),
        (3, sides({"spine": [("x", -17)], "chest": [("x", -9), ("z", 10)], "head": [("x", -15)], "upper_arm.S": [("y", -26), ("x", 12)],
                   "forearm.S": [("x", -35)], "thigh.S": [("x", -8)], "shin.S": [("x", 14)], "pelvis_loc": (0, 0.07, -0.03)})),
        (11, NEUTRAL)]),
    "Death": (False, [
        (0, NEUTRAL),
        (5, sides({"spine": [("x", -13)], "head": [("x", -16)], "thigh.S": [("x", -16)], "shin.S": [("x", 38)],
                   "upper_arm.S": [("y", -20)], "pelvis_loc": (0, 0.02, -0.13)})),
        (12, sides({"root": [("x", -52)], "spine": [("x", -6)], "head": [("x", -10)], "thigh.S": [("x", -10)], "shin.S": [("x", 30)],
                    "upper_arm.S": [("y", -52), ("x", 15)], "forearm.S": [("x", -25)], "root_loc": (0, 0, 0.05)})),
        (18, sides({"root": [("x", -88)], "head": [("x", 6), ("z", 18)], "upper_arm.S": [("y", -68)], "forearm.S": [("x", -18)],
                    "thigh.L": [("x", 6), ("y", -8)], "thigh.R": [("x", -4), ("y", 10)], "shin.S": [("x", 10)], "root_loc": (0, 0, 0.14)})),
        (26, sides({"root": [("x", -88)], "head": [("x", 6), ("z", 18)], "upper_arm.S": [("y", -70)], "forearm.S": [("x", -16)],
                    "thigh.L": [("x", 6), ("y", -8)], "thigh.R": [("x", -4), ("y", 10)], "shin.S": [("x", 8)], "root_loc": (0, 0, 0.14)}))]),
}


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def author_actions(armature, names):
    """Creates one action per name on `armature` from POSES."""
    bpy.context.view_layer.objects.active = armature
    rest = {bone.name: bone.matrix_local.to_3x3() for bone in armature.data.bones}
    armature.animation_data_create()
    created = []
    for name in names:
        loop, keys = POSES[name]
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
                offset = Vector(pose.get(pose_bone.name + "_loc", (0, 0, 0)))
                pose_bone.location = basis.inverted() @ offset
                pose_bone.keyframe_insert("rotation_quaternion", frame=frame + 1)
                if pose_bone.name in ("root", "pelvis"):
                    pose_bone.keyframe_insert("location", frame=frame + 1)
        action.use_frame_range = True
        action.frame_start, action.frame_end = 1, keys[-1][0] + 1
        action.use_cyclic = loop
        created.append(action)
    armature.animation_data.action = None
    for pose_bone in armature.pose.bones:
        pose_bone.rotation_quaternion = Quaternion()
        pose_bone.location = Vector()
    return created


def export_glb(path, objects, with_images):
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_yup=True,
                              export_animations=True, export_animation_mode="ACTIONS", export_force_sampling=True,
                              export_skins=True, export_image_format="AUTO" if with_images else "NONE",
                              export_materials="EXPORT", export_optimize_animation_size=False, export_anim_slide_to_zero=True)
    print("exported", os.path.relpath(path, ROOT), "%.1f MB" % (os.path.getsize(path) / 1e6))


# ---------------------------------------------------------------- bard extras
def build_bard_animations():
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "art/characters/bard/bard_base_v01.glb"))
    armature = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for obj in [o for o in bpy.data.objects if o is not armature]:
        bpy.data.objects.remove(obj, do_unlink=True)
    for action in list(bpy.data.actions):                 # keep the file to the new actions only
        bpy.data.actions.remove(action)
    author_actions(armature, ["Run", "Attack", "Cast", "Hit", "Death"])
    export_glb(os.path.join(ROOT, "art/characters/bard/bard_animations_v01.glb"), [armature], False)


# ------------------------------------------------------------------ enemy rig
# Joint positions measured on enemy_base_v01 (metres, Z up, faces -Y). Right side is mirrored.
ENEMY_JOINTS = {
    "root": ((0, 0, 0), (0, 0, 0.78)), "pelvis": ((0, 0, 0.78), (0, 0, 0.92)), "spine": ((0, 0, 0.92), (0, 0, 1.12)),
    "chest": ((0, 0, 1.12), (0, 0, 1.46)), "neck": ((0, -0.02, 1.46), (0, -0.04, 1.60)), "head": ((0, -0.04, 1.60), (0, -0.04, 1.86)),
    "clavicle.L": ((0.04, 0, 1.44), (0.33, 0, 1.44)), "upper_arm.L": ((0.33, 0, 1.44), (0.46, -0.02, 1.08)),
    "forearm.L": ((0.46, -0.02, 1.08), (0.49, -0.06, 0.80)), "hand.L": ((0.49, -0.06, 0.80), (0.50, -0.08, 0.64)),
    "thigh.L": ((0.17, 0, 0.74), (0.23, -0.01, 0.42)), "shin.L": ((0.23, -0.01, 0.42), (0.25, 0.02, 0.11)),
    "foot.L": ((0.25, 0.02, 0.11), (0.27, -0.2, 0.0)),
}
PARENTS = {"pelvis": "root", "spine": "pelvis", "chest": "spine", "neck": "chest", "head": "neck", "clavicle": "chest",
           "upper_arm": "clavicle", "forearm": "upper_arm", "hand": "forearm", "thigh": "pelvis", "shin": "thigh", "foot": "shin"}
# Bone Z axes of the bard rig, reused as roll references so attachments line up on both rigs.
ROLL_Z = {"root": (0, -1, 0), "pelvis": (0, -1, 0), "spine": (0, -1, 0), "chest": (0, -1, 0), "neck": (0, -1, 0), "head": (0, -1, 0),
          "clavicle.L": (-0.68, -0.55, 0.49), "upper_arm.L": (0.40, 0.85, 0.33), "forearm.L": (0.41, 0.90, 0.14), "hand.L": (0.91, 0.06, 0.42),
          "thigh.L": (0.03, 1.0, 0.0), "shin.L": (-0.03, 1.0, 0.0), "foot.L": (-0.03, 0.60, -0.80)}


def build_enemy_armature():
    data = bpy.data.armatures.new("CT_Enemy_Rig")
    armature = bpy.data.objects.new("CT_Enemy_Rig", data)
    bpy.context.collection.objects.link(armature)
    bpy.context.view_layer.objects.active = armature
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail) in ENEMY_JOINTS.items():
        for side in ((".L", 1), (".R", -1)) if name.endswith(".L") else (("", 1),):
            bone_name = name[:-2] + side[0] if side[0] else name
            bone = data.edit_bones.new(bone_name)
            bone.head = (head[0] * side[1], head[1], head[2])
            bone.tail = (tail[0] * side[1], tail[1], tail[2])
            z = ROLL_Z[name]
            bone.align_roll(Vector((z[0] * side[1], z[1], z[2])))
    for bone in data.edit_bones:
        base = bone.name.split(".")[0]
        suffix = bone.name[len(base):]
        parent = PARENTS.get(base)
        if parent:
            bone.parent = data.edit_bones.get(parent + suffix) or data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return armature


def segment_distance(points, a, b):
    ab = b - a
    t = np.clip(((points - a) @ ab) / max(float(ab @ ab), 1e-9), 0.0, 1.0)
    return np.linalg.norm(points - (a + t[:, None] * ab), axis=1)


def skin_by_regions(mesh_object, armature):
    """Distance based skin weights with body-region masks.

    The enemy mesh is an unstructured scan-like surface on which Blender's
    automatic (bone heat) weights are unreliable, so weights are computed here:
    every vertex is bound to the bones of its own region (arm / leg / trunk) with
    an inverse-distance falloff, which keeps arms from dragging the torso.
    """
    mesh = mesh_object.data
    points = np.array([mesh_object.matrix_world @ v.co for v in mesh.vertices])
    x, z = points[:, 0], points[:, 2]
    segments = {bone.name: (np.array(armature.matrix_world @ bone.head_local), np.array(armature.matrix_world @ bone.tail_local))
                for bone in armature.data.bones if bone.name != "root"}
    distance = {name: segment_distance(points, a, b) for name, (a, b) in segments.items()}
    weights = {name: np.zeros(len(points)) for name in segments}
    # Arms hang clear of the torso between hip and chest height; the torso is a little wider at the belt.
    arm = (np.abs(x) > np.where(z < 0.8, 0.385, 0.345)) & (z < 1.16) & (z > 0.55)
    leg = (z < 0.62) & ~arm
    trunk = ~arm & ~leg
    for side, sign in ((".L", 1), (".R", -1)):
        on_side = (x * sign) >= 0
        for region, bones, power in ((arm, ["upper_arm", "forearm", "hand"], 6.0), (leg, ["thigh", "shin", "foot"], 5.0)):
            mask = region & on_side
            for bone in bones:
                weights[bone + side][mask] = 1.0 / (distance[bone + side][mask] + 0.02) ** power
        # Shoulders: blend the upper arm into the trunk near the shoulder joint.
        shoulder = trunk & on_side & (np.abs(x) > 0.24) & (z > 1.1) & (z < 1.6)
        weights["upper_arm" + side][shoulder] = np.clip((np.abs(x[shoulder]) - 0.24) / 0.14, 0, 1) * 30.0 / (distance["upper_arm" + side][shoulder] + 0.05)
        weights["clavicle" + side][shoulder] += 12.0 / (distance["clavicle" + side][shoulder] + 0.05)
        # Hips: let the thigh pull the lower trunk a little.
        hip = trunk & on_side & (z < 0.8)
        weights["thigh" + side][hip] = np.clip((0.8 - z[hip]) / 0.18, 0, 1) * 20.0 / (distance["thigh" + side][hip] + 0.05)
    for bone in ("pelvis", "spine", "chest", "neck", "head"):
        weights[bone][trunk] += 1.0 / (distance[bone][trunk] + 0.03) ** 4.0
    weights["head"][trunk & (z > 1.62)] += 1e6       # helmet and horns stay rigid
    names = list(weights)
    matrix = np.stack([weights[name] for name in names], axis=1)
    matrix /= np.maximum(matrix.sum(axis=1, keepdims=True), 1e-9)
    # Laplacian smoothing over mesh edges softens the region borders.
    edges = np.array([edge.vertices[:] for edge in mesh.edges])
    degree = np.zeros(len(points))
    np.add.at(degree, edges[:, 0], 1.0)
    np.add.at(degree, edges[:, 1], 1.0)
    for _ in range(6):
        neighbours = np.zeros_like(matrix)
        np.add.at(neighbours, edges[:, 0], matrix[edges[:, 1]])
        np.add.at(neighbours, edges[:, 1], matrix[edges[:, 0]])
        matrix = 0.5 * matrix + 0.5 * neighbours / np.maximum(degree, 1.0)[:, None]
    # Keep the four strongest influences per vertex.
    order = np.argsort(matrix, axis=1)[:, :-4]
    np.put_along_axis(matrix, order, 0.0, axis=1)
    matrix /= np.maximum(matrix.sum(axis=1, keepdims=True), 1e-9)
    for column, name in enumerate(names):
        group = mesh_object.vertex_groups.new(name=name)
        for index in np.nonzero(matrix[:, column] > 0.01)[0]:
            group.add([int(index)], float(matrix[index, column]), "REPLACE")
    modifier = mesh_object.modifiers.new("Armature", "ARMATURE")
    modifier.object = armature
    mesh_object.parent = armature


def build_enemy():
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "art/characters/enemy/enemy_base_v01.glb"))
    mesh_object = next(o for o in bpy.data.objects if o.type == "MESH")
    mesh_object.name = "EnemyBody"
    armature = build_enemy_armature()
    skin_by_regions(mesh_object, armature)
    author_actions(armature, ["Idle", "Walk", "Run", "Attack", "Cast", "Hit", "Death"])
    export_glb(os.path.join(ROOT, "art/characters/enemy/enemy_rigged_v01.glb"), [armature, mesh_object], False)


if __name__ == "__main__":
    build_bard_animations()
    build_enemy()

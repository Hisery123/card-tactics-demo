"""Environment smoke test asset: NOT production art.

Builds a tiny rigged + animated prop entirely from the Blender Python API and
exports it as GLB, to prove the headless pipeline end to end:
mesh -> PBR material -> armature + skin weights -> keyframed action -> GLB.

    blender --background --python tools/blender/smoke/generate_smoke_asset.py -- --output <dir>

Default output is `<repo>/tmp_cloud_verify/` (git-ignored).
"""

import argparse
import math
import os
import sys

import bpy

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))


def parse_arguments():
    script_args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default=os.path.join(REPO_ROOT, "tmp_cloud_verify"))
    return parser.parse_args(script_args)


def main():
    args = parse_arguments()
    os.makedirs(args.output, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)

    # Mesh: a 2 m tall pillar with a few height segments so it can bend.
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0.0, 0.0, 1.0))
    pillar = bpy.context.object
    pillar.name = "SmokePillar"
    pillar.scale = (0.4, 0.4, 2.0)
    bpy.ops.object.transform_apply(scale=True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.subdivide(number_cuts=3)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Material: plain Principled BSDF values, which glTF maps to PBR.
    material = bpy.data.materials.new("M_SmokePillar")
    material.use_nodes = True
    principled = material.node_tree.nodes["Principled BSDF"]
    principled.inputs["Base Color"].default_value = (0.8, 0.35, 0.1, 1.0)
    principled.inputs["Roughness"].default_value = 0.6
    principled.inputs["Metallic"].default_value = 0.0
    pillar.data.materials.append(material)

    # Rig: two-bone chain, automatic weights.
    armature_data = bpy.data.armatures.new("SmokeRig")
    rig = bpy.data.objects.new("SmokeRig", armature_data)
    bpy.context.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    root = armature_data.edit_bones.new("root")
    root.head, root.tail = (0.0, 0.0, 0.0), (0.0, 0.0, 1.0)
    tip = armature_data.edit_bones.new("tip")
    tip.head, tip.tail = (0.0, 0.0, 1.0), (0.0, 0.0, 2.0)
    tip.parent = root
    tip.use_connect = True
    bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.select_all(action="DESELECT")
    pillar.select_set(True)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.parent_set(type="ARMATURE_AUTO")

    # Animation: a one-second sway on the tip bone.
    rig.animation_data_create()
    rig.animation_data.action = bpy.data.actions.new("sway")
    pose_tip = rig.pose.bones["tip"]
    pose_tip.rotation_mode = "XYZ"
    for frame, angle in ((1, 0.0), (12, math.radians(35.0)), (24, 0.0)):
        pose_tip.rotation_euler = (angle, 0.0, 0.0)
        pose_tip.keyframe_insert("rotation_euler", frame=frame)
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = 1, 24

    filepath = os.path.join(args.output, "smoke_rigged_pillar.glb")
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_animations=True,
        export_skins=True,
    )
    print(f"Exported {filepath}")


if __name__ == "__main__":
    main()

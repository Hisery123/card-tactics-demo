"""Normalize and export the approved Forest Vertical Slice assets."""

import os
from mathutils import Matrix, Vector

import bpy


OUTPUT_ROOT = r"D:\card-tactics-prototype\art\environments\forest\models"
ASSETS = (
    ("trees/env_forest_tree_a_lod0.glb", r"D:\art\asset\blender.glb", "Object_22", 1.0),
    ("trees/env_forest_tree_b_lod0.glb", r"D:\art\asset\blender.glb", "Object_23", 1.0),
    ("bushes/env_forest_bush_a_lod0.glb", r"D:\art\asset\stylized_bush.glb", None, 1.0),
    ("bushes/env_forest_bush_b_lod0.glb", r"D:\art\asset\devongreen_stylized_plant.glb", None, 1.0),
    ("rocks/env_forest_rock_a_lod0.glb", r"D:\art\asset\stylized_rock_agustin_honnun.glb", None, 0.01),
    ("rocks/env_forest_rock_b_lod0.glb", r"D:\art\asset\stylized_rock.glb", None, 1.0),
)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for collection in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for item in list(collection):
            collection.remove(item)


def import_glb(filepath):
    bpy.ops.import_scene.gltf(filepath=filepath)


def normalize_object(obj, scale_factor):
    world_matrix = obj.matrix_world.copy()
    scale_matrix = Matrix.Scale(scale_factor, 4)
    obj.data = obj.data.copy()
    obj.data.transform(scale_matrix @ world_matrix)
    obj.matrix_world = Matrix.Identity(4)
    corners = [Vector(corner) for corner in obj.bound_box]
    minimum = Vector((min(p.x for p in corners), min(p.y for p in corners), min(p.z for p in corners)))
    maximum = Vector((max(p.x for p in corners), max(p.y for p in corners), max(p.z for p in corners)))
    offset = Vector((-(minimum.x + maximum.x) * 0.5, -(minimum.y + maximum.y) * 0.5, -minimum.z))
    obj.data.transform(Matrix.Translation(offset))
    obj.data.update()
    obj.name = os.path.splitext(os.path.basename(bpy.context.scene.get("output_name", "asset")))[0]


def export_one(relative_output, source, object_name, scale_factor):
    clear_scene()
    import_glb(source)
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if object_name:
        meshes = [obj for obj in meshes if obj.name == object_name]
    if len(meshes) != 1:
        raise RuntimeError(f"Expected one mesh for {relative_output}, found {[obj.name for obj in meshes]}")
    obj = meshes[0]
    bpy.context.scene["output_name"] = relative_output
    normalize_object(obj, scale_factor)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    output = os.path.join(OUTPUT_ROOT, relative_output)
    os.makedirs(os.path.dirname(output), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=output,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )
    print(f"FOREST_ASSET_EXPORTED={output}")


def main():
    for specification in ASSETS:
        export_one(*specification)
    print(f"FOREST_VERTICAL_SLICE_ASSETS_COMPLETE count={len(ASSETS)}")


if __name__ == "__main__":
    main()

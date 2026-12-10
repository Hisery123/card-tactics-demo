"""Audit environment FBX/GLB assets in Blender background mode."""

import argparse
import json
import os
import sys

import bpy


def arguments():
    values = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", required=True)
    parser.add_argument("--output", required=True)
    return parser.parse_args(values)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.materials, bpy.data.images):
        for datablock in list(datablocks):
            datablocks.remove(datablock)


def import_asset(path):
    extension = os.path.splitext(path)[1].lower()
    if extension in (".glb", ".gltf"):
        bpy.ops.import_scene.gltf(filepath=path)
    elif extension == ".fbx":
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        raise ValueError(f"Unsupported extension: {extension}")


def audit(path):
    clear_scene()
    result = {"path": path, "bytes": os.path.getsize(path)}
    try:
        import_asset(path)
    except Exception as error:
        result["error"] = repr(error)
        return result

    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    triangles = 0
    vertices = 0
    material_names = set()
    minimum = [float("inf")] * 3
    maximum = [float("-inf")] * 3
    for obj in meshes:
        vertices += len(obj.data.vertices)
        triangles += sum(max(0, len(poly.vertices) - 2) for poly in obj.data.polygons)
        material_names.update(slot.material.name for slot in obj.material_slots if slot.material)
        for corner in obj.bound_box:
            point = obj.matrix_world @ __import__("mathutils").Vector(corner)
            for axis in range(3):
                minimum[axis] = min(minimum[axis], point[axis])
                maximum[axis] = max(maximum[axis], point[axis])

    images = []
    for image in bpy.data.images:
        images.append({
            "name": image.name,
            "size": list(image.size),
            "packed": image.packed_file is not None,
            "filepath": image.filepath,
        })
    mesh_details = []
    for obj in meshes:
        dimensions = list(obj.dimensions)
        mesh_details.append({
            "name": obj.name,
            "triangles": sum(max(0, len(poly.vertices) - 2) for poly in obj.data.polygons),
            "vertices": len(obj.data.vertices),
            "dimensions": dimensions,
            "materials": [slot.material.name for slot in obj.material_slots if slot.material],
        })
    result.update({
        "objects": len(bpy.context.scene.objects),
        "mesh_objects": len(meshes),
        "vertices": vertices,
        "triangles": triangles,
        "materials": sorted(material_names),
        "material_count": len(material_names),
        "images": images,
        "mesh_details": mesh_details,
        "dimensions": [maximum[i] - minimum[i] for i in range(3)] if meshes else [0, 0, 0],
        "minimum": minimum if meshes else [0, 0, 0],
        "maximum": maximum if meshes else [0, 0, 0],
        "armatures": sum(1 for obj in bpy.context.scene.objects if obj.type == "ARMATURE"),
        "animations": len(bpy.data.actions),
    })
    return result


def main():
    args = arguments()
    candidates = []
    for root, _, filenames in os.walk(args.input):
        for filename in filenames:
            if os.path.splitext(filename)[1].lower() in (".glb", ".gltf", ".fbx"):
                candidates.append(os.path.join(root, filename))
    results = [audit(path) for path in sorted(candidates)]
    with open(args.output, "w", encoding="utf-8") as stream:
        json.dump(results, stream, ensure_ascii=False, indent=2)
    print(f"ENVIRONMENT_ASSET_AUDIT_COMPLETE count={len(results)} output={args.output}")


if __name__ == "__main__":
    main()

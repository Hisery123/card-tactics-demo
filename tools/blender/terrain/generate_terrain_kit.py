r"""Generate the prototype modular terrain GLB kit.

Run with Blender, not regular Python:
    blender --background --python generate_terrain_kit.py

Optional arguments after `--`:
    --output path/to/models   (default: <repo>/art/environments/terrain_kit/models)
    --size 2.0
    --thickness 0.12
    --resolution 8
    --profile production
"""

import argparse
import math
import os
import sys

import bpy


# Resolved from this file's location so the script runs on any OS / checkout path.
DEFAULT_OUTPUT = os.path.normpath(
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "art", "environments", "terrain_kit", "models")
)

# Replace empty values with production texture paths when PBR sets are ready.
# Concept images with baked lighting should not be connected directly here.
MATERIAL_TEXTURES = {
    "grass": {"base_color": "", "normal": "", "roughness": "", "metallic": "", "ao": ""},
    "dirt": {"base_color": "", "normal": "", "roughness": "", "metallic": "", "ao": ""},
    "path": {"base_color": "", "normal": "", "roughness": "", "metallic": "", "ao": ""},
}

MATERIAL_COLORS = {
    # Placeholder palette derived from the approved painterly art direction.
    # Production assets replace these colors with seamless PBR texture sets.
    "grass": (0.25, 0.48, 0.055, 1.0),
    "dirt": (0.43, 0.235, 0.085, 1.0),
    "path": (0.55, 0.34, 0.13, 1.0),
    "edge": (0.16, 0.085, 0.025, 1.0),
}

LEGACY_TILE_DEFINITIONS = [
    ("base/tile_base_grass_a", "grass"),
    ("base/tile_base_dirt_a", "dirt"),
    ("transition/tile_transition_grass_dirt_straight_a", "transition_straight"),
    ("transition/tile_transition_grass_dirt_corner_in_a", "transition_corner_in"),
    ("transition/tile_transition_grass_dirt_corner_out_a", "transition_corner_out"),
    ("path/tile_path_straight_a", "path_straight"),
    ("path/tile_path_curve_a", "path_curve"),
    ("path/tile_path_cross_a", "path_cross"),
    ("edge/tile_edge_outer_grass_a", "edge_grass"),
    ("edge/tile_edge_outer_dirt_a", "edge_dirt"),
]

# The material-blend workflow only needs reusable surface/edge geometry. Flat
# transition and path variants remain available through --profile legacy.
PRODUCTION_TILE_DEFINITIONS = [
    ("base/tile_base_grass_a", "grass"),
    ("base/tile_base_dirt_a", "dirt"),
    ("edge/tile_edge_outer_grass_a", "edge_grass"),
    ("edge/tile_edge_outer_dirt_a", "edge_dirt"),
]


def parse_arguments():
    script_args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", default=DEFAULT_OUTPUT)
    parser.add_argument("--size", type=float, default=2.0)
    parser.add_argument("--thickness", type=float, default=0.12)
    parser.add_argument("--resolution", type=int, default=8)
    parser.add_argument("--profile", choices=("production", "legacy"), default="production")
    return parser.parse_args(script_args)


def clear_scene():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for material in list(bpy.data.materials):
        bpy.data.materials.remove(material)


def connect_texture(material, principled, texture_kind, path):
    if not path or not os.path.isfile(path):
        return
    nodes = material.node_tree.nodes
    links = material.node_tree.links
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.load(path, check_existing=True)
    if texture_kind == "base_color":
        texture.image.colorspace_settings.name = "sRGB"
        links.new(texture.outputs["Color"], principled.inputs["Base Color"])
    elif texture_kind == "roughness":
        texture.image.colorspace_settings.name = "Non-Color"
        links.new(texture.outputs["Color"], principled.inputs["Roughness"])
    elif texture_kind == "normal":
        texture.image.colorspace_settings.name = "Non-Color"
        normal = nodes.new("ShaderNodeNormalMap")
        links.new(texture.outputs["Color"], normal.inputs["Color"])
        links.new(normal.outputs["Normal"], principled.inputs["Normal"])
    elif texture_kind == "metallic":
        texture.image.colorspace_settings.name = "Non-Color"
        links.new(texture.outputs["Color"], principled.inputs["Metallic"])
    elif texture_kind == "ao":
        # glTF has no standalone Principled AO input. Keep the image datablock
        # available for validation/export; Godot consumes AO in its terrain shader.
        texture.image.colorspace_settings.name = "Non-Color"
        texture.label = "AO_FOR_GODOT_TERRAIN_SHADER"


def create_material(surface):
    material = bpy.data.materials.new(f"mat_terrain_{surface}")
    material.use_nodes = True
    principled = next(
        (node for node in material.node_tree.nodes if node.type == "BSDF_PRINCIPLED"),
        None,
    )
    if principled is None:
        principled = material.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
    principled.inputs["Base Color"].default_value = MATERIAL_COLORS[surface]
    principled.inputs["Roughness"].default_value = 0.92
    principled.inputs["Metallic"].default_value = 0.0
    for texture_kind, path in MATERIAL_TEXTURES.get(surface, {}).items():
        connect_texture(material, principled, texture_kind, path)
    return material


def top_surface(pattern, x, y, half_size):
    nx = x / half_size
    ny = y / half_size
    if pattern in ("grass", "edge_grass"):
        return "grass"
    if pattern in ("dirt", "edge_dirt"):
        return "dirt"
    if pattern == "transition_straight":
        return "grass" if ny > 0.0 else "dirt"
    if pattern == "transition_corner_in":
        return "grass" if nx > 0.0 and ny > 0.0 else "dirt"
    if pattern == "transition_corner_out":
        return "grass" if nx > 0.0 or ny > 0.0 else "dirt"
    road_half_width = 0.24
    if pattern == "path_straight":
        return "path" if abs(nx) <= road_half_width else "grass"
    if pattern == "path_cross":
        return "path" if abs(nx) <= road_half_width or abs(ny) <= road_half_width else "grass"
    if pattern == "path_curve":
        radius = 0.52
        distance = math.sqrt((nx + 0.5) ** 2 + (ny - 0.5) ** 2)
        return "path" if abs(distance - radius) <= road_half_width else "grass"
    return "grass"


def create_tile(name, pattern, size, thickness, resolution, materials):
    half = size * 0.5
    vertices = []
    faces = []
    material_indices = []
    uv_per_face = []

    # Independent top quads keep UVs stable and make material-region extension simple.
    for row in range(resolution):
        y0 = -half + size * row / resolution
        y1 = -half + size * (row + 1) / resolution
        for column in range(resolution):
            x0 = -half + size * column / resolution
            x1 = -half + size * (column + 1) / resolution
            start = len(vertices)
            vertices.extend(((x0, y0, 0.0), (x1, y0, 0.0), (x1, y1, 0.0), (x0, y1, 0.0)))
            faces.append((start, start + 1, start + 2, start + 3))
            surface = top_surface(pattern, (x0 + x1) * 0.5, (y0 + y1) * 0.5, half)
            material_indices.append(("grass", "dirt", "path", "edge").index(surface))
            uv_per_face.append(((x0 / size + 0.5, y0 / size + 0.5),
                                (x1 / size + 0.5, y0 / size + 0.5),
                                (x1 / size + 0.5, y1 / size + 0.5),
                                (x0 / size + 0.5, y1 / size + 0.5)))

    # One closed slab supplies a clean silhouette. Gameplay collision remains separate.
    bottom = -thickness
    slab_vertices = ((-half, -half, bottom), (half, -half, bottom),
                     (half, half, bottom), (-half, half, bottom),
                     (-half, -half, 0.0), (half, -half, 0.0),
                     (half, half, 0.0), (-half, half, 0.0))
    base = len(vertices)
    vertices.extend(slab_vertices)
    slab_faces = ((0, 3, 2, 1), (0, 1, 5, 4), (1, 2, 6, 5),
                  (2, 3, 7, 6), (3, 0, 4, 7))
    for face in slab_faces:
        faces.append(tuple(base + index for index in face))
        material_indices.append(3)
        uv_per_face.append(((0, 0), (1, 0), (1, 1), (0, 1)))

    mesh = bpy.data.meshes.new(f"{name}_mesh")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    uv_layer = mesh.uv_layers.new(name="UVMap")
    for polygon, material_index, uvs in zip(mesh.polygons, material_indices, uv_per_face):
        polygon.material_index = material_index
        for loop_index, uv in zip(polygon.loop_indices, uvs):
            uv_layer.data[loop_index].uv = uv

    tile = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(tile)
    for surface in ("grass", "dirt", "path", "edge"):
        tile.data.materials.append(materials[surface])
    tile["terrain_tile_size_m"] = size
    tile["terrain_tile_thickness_m"] = thickness
    tile["terrain_pattern"] = pattern
    tile["visual_only"] = True
    return tile


def export_tile(tile, filepath):
    os.makedirs(os.path.dirname(filepath), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    tile.select_set(True)
    bpy.context.view_layer.objects.active = tile
    bpy.ops.export_scene.gltf(
        filepath=filepath,
        export_format="GLB",
        use_selection=True,
        export_yup=True,
        export_apply=True,
        export_materials="EXPORT",
        export_animations=False,
        export_cameras=False,
        export_lights=False,
    )


def main():
    args = parse_arguments()
    if args.size <= 0.0 or args.thickness <= 0.0 or args.resolution < 2:
        raise ValueError("size/thickness must be positive and resolution must be >= 2")
    clear_scene()
    materials = {surface: create_material(surface) for surface in MATERIAL_COLORS}
    generated = []
    definitions = LEGACY_TILE_DEFINITIONS if args.profile == "legacy" else PRODUCTION_TILE_DEFINITIONS
    for relative_name, pattern in definitions:
        object_name = os.path.basename(relative_name)
        tile = create_tile(object_name, pattern, args.size, args.thickness, args.resolution, materials)
        filepath = os.path.join(args.output, f"{relative_name}.glb")
        export_tile(tile, filepath)
        generated.append(filepath)
        bpy.data.objects.remove(tile, do_unlink=True)
    print("TERRAIN_KIT_BUILD_COMPLETE")
    print(f"TILE_SIZE={args.size}")
    print(f"TILE_THICKNESS={args.thickness}")
    print(f"GENERATED_COUNT={len(generated)}")
    print(f"PROFILE={args.profile}")
    for filepath in generated:
        print(f"GENERATED={filepath}")


if __name__ == "__main__":
    main()

extends SceneTree
## Turns art/environments/kit/kit_manifest.json into wrapper scenes and
## TerrainPropDefinition resources (visual GLB + optional collision proxy,
## light and light pool), as required by docs/ENVIRONMENT_ASSET_SPEC.md.
##   godot --headless --import
##   godot --headless --script res://tools/world/build_kit_scenes.gd
## Rerun after build_environment_kit.py; generated files are committed.

const MANIFEST := "res://art/environments/kit/kit_manifest.json"
const LIGHT_POOL_SHADER := "res://shaders/environment/light_pool.gdshader"


func _initialize() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	var count := 0
	for entry: Dictionary in manifest["assets"]:
		_build(entry)
		count += 1
	print("build_kit_scenes: wrote %d wrapper scenes and definitions" % count)
	quit()


func _build(entry: Dictionary) -> void:
	var id := str(entry["id"])
	var group := str(entry["group"])
	var root := Node3D.new()
	root.name = id.to_pascal_case()
	var visual := (load(str(entry["glb"])) as PackedScene).instantiate() as Node3D
	visual.name = "Visual"
	root.add_child(visual)
	visual.owner = root
	var blocks := false
	if entry["collision"] != null:
		blocks = true
		var spec: Array = entry["collision"]
		var body := StaticBody3D.new()
		body.name = "Collision"
		root.add_child(body)
		body.owner = root
		var shape_node := CollisionShape3D.new()
		shape_node.name = "CollisionShape3D"
		if str(spec[0]) == "cylinder":
			var cylinder := CylinderShape3D.new()
			cylinder.radius = float(spec[1])
			cylinder.height = float(spec[2])
			shape_node.shape = cylinder
			shape_node.position.y = float(spec[2]) * 0.5
		else:
			var box := BoxShape3D.new()
			box.size = Vector3(float(spec[1]), float(spec[3]), float(spec[2]))
			shape_node.shape = box
			shape_node.position.y = float(spec[3]) * 0.5
		body.add_child(shape_node)
		shape_node.owner = root
	if entry["light"] != null:
		var spec: Dictionary = entry["light"]
		var color := Color(float(spec["color"][0]), float(spec["color"][1]), float(spec["color"][2]))
		var light := OmniLight3D.new()
		light.name = "Light"
		light.light_color = color
		light.light_energy = float(spec["energy"])
		light.omni_range = float(spec["range"])
		light.position.y = float(spec["height"])
		light.shadow_enabled = false
		root.add_child(light)
		light.owner = root
		var pool := MeshInstance3D.new()
		pool.name = "LightPool"
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * float(spec["range"]) * 0.9
		pool.mesh = plane
		var material := ShaderMaterial.new()
		material.shader = load(LIGHT_POOL_SHADER)
		material.set_shader_parameter(&"light_color", color)
		pool.material_override = material
		pool.position.y = 0.04
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(pool)
		pool.owner = root
	var scene := PackedScene.new()
	scene.pack(root)
	var scene_path := "res://scenes/environment/kit/%s/%s.tscn" % [group, id]
	DirAccess.make_dir_recursive_absolute(scene_path.get_base_dir())
	ResourceSaver.save(scene, scene_path)
	root.free()

	var definition := TerrainPropDefinition.new()
	definition.prop_id = StringName(id)
	definition.scene = load(scene_path)
	definition.asset_status = TerrainPropDefinition.AssetStatus.VERTICAL_SLICE
	definition.asset_version = &"v001"
	definition.source_asset_path = str(entry["glb"])
	definition.tags = PackedStringArray(entry["tags"])
	definition.footprint_cells = Vector2i(int(entry["footprint"][0]), int(entry["footprint"][1]))
	definition.blocks_movement = blocks
	definition.collision_policy = TerrainPropDefinition.CollisionPolicy.SIMPLE_PROXY if blocks else TerrainPropDefinition.CollisionPolicy.NONE
	var definition_path := "res://resources/environment/kit/%s/%s.tres" % [group, id]
	DirAccess.make_dir_recursive_absolute(definition_path.get_base_dir())
	ResourceSaver.save(definition, definition_path)

@tool
class_name TerrainMapBuilder
extends Node3D

const CARDINAL_DIRECTIONS: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

enum RenderMode {
	SCENE_TILES,
	BLENDED_GRID_MESH,
}

var _generated_surface_mesh: ArrayMesh

@export var terrain_map: TerrainMapData
@export var tile_set: TerrainTileSet
@export var material_set: TerrainMaterialSet
@export var render_mode: RenderMode = RenderMode.BLENDED_GRID_MESH
@export_range(1, 16, 1) var blend_subdivisions_per_cell: int = 6
@export var use_control_map: bool = false
@export var control_map: Texture2D
@export var build_on_ready: bool = true
@export var preview_in_editor: bool = true
@export var generate_shared_collision: bool = true
@export var generated_root_name: StringName = &"GeneratedTerrain"
@export_tool_button("Rebuild Terrain") var rebuild_button: Callable = rebuild
@export_tool_button("Clear Generated Terrain") var clear_button: Callable = clear_generated


func _ready() -> void:
	if build_on_ready and (not Engine.is_editor_hint() or preview_in_editor):
		rebuild.call_deferred()


func rebuild() -> void:
	clear_generated()
	_generated_surface_mesh = null
	if terrain_map == null:
		push_warning("TerrainMapBuilder requires a terrain_map resource.")
		return
	if render_mode == RenderMode.SCENE_TILES and tile_set == null:
		push_warning("Scene Tile rendering requires a tile_set resource.")
		return
	if render_mode == RenderMode.BLENDED_GRID_MESH and material_set == null:
		push_warning("Blended Grid rendering requires a material_set resource.")
		return
	var validation_errors := terrain_map.validate_rows()
	if not validation_errors.is_empty():
		for error in validation_errors:
			push_error(error)
		return

	var generated_root := Node3D.new()
	generated_root.name = generated_root_name
	add_child(generated_root)
	if Engine.is_editor_hint():
		generated_root.owner = get_tree().edited_scene_root

	if render_mode == RenderMode.BLENDED_GRID_MESH:
		_build_blended_surface(generated_root)
	else:
		for row in range(terrain_map.get_height()):
			for column in range(terrain_map.get_width()):
				_build_cell(generated_root, Vector2i(column, row))
	if generate_shared_collision:
		_build_shared_collision(generated_root)


func clear_generated() -> void:
	var existing := get_node_or_null(NodePath(String(generated_root_name)))
	if existing != null:
		existing.free()


func _build_cell(parent: Node3D, cell: Vector2i) -> void:
	var token := terrain_map.get_token(cell)
	if token == "V":
		return
	var specification := _resolve_tile_specification(cell, token)
	var candidates := tile_set.find_candidates(
		specification.category,
		specification.surface,
		specification.shape
	)
	var tile_data := tile_set.choose_deterministic(candidates, cell, terrain_map.seed)
	if tile_data == null:
		push_warning("No terrain tile matches token %s at %s." % [token, cell])
		return
	var quarter_turns: int = specification.rotation
	if not tile_data.supports_rotation(quarter_turns):
		quarter_turns = tile_data.allowed_rotations[0] if not tile_data.allowed_rotations.is_empty() else 0
	var instance := tile_data.scene.instantiate() as Node3D
	if instance == null:
		push_warning("Terrain tile scene %s must have a Node3D root." % tile_data.tile_id)
		return
	instance.name = "%s_%02d_%02d" % [tile_data.tile_id, cell.y, cell.x]
	parent.add_child(instance)
	if Engine.is_editor_hint():
		instance.owner = get_tree().edited_scene_root
	instance.position = _cell_to_local_position(cell)
	instance.rotation.y = -float(quarter_turns) * PI * 0.5
	instance.set_meta(&"terrain_tile_id", tile_data.tile_id)
	instance.set_meta(&"terrain_cell", cell)
	instance.set_meta(&"walkable", tile_data.walkable)


func _build_blended_surface(parent: Node3D) -> void:
	var material_errors := material_set.validate()
	if not material_errors.is_empty():
		for error in material_errors:
			push_error(error)
		return
	var missing_tokens := _find_missing_material_tokens()
	if not missing_tokens.is_empty():
		push_error("TerrainMapBuilder has no material layer for tokens: %s" % ", ".join(missing_tokens))
		return
	var surface_tool := SurfaceTool.new()
	surface_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(terrain_map.get_height()):
		for column in range(terrain_map.get_width()):
			if terrain_map.get_token(Vector2i(column, row)) == "V":
				continue
			_append_blended_cell(surface_tool, Vector2i(column, row))
	surface_tool.generate_tangents()
	var mesh := surface_tool.commit()
	_generated_surface_mesh = mesh
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "BlendedTerrainSurface"
	mesh_instance.mesh = mesh
	var shader_material := material_set.create_shader_material()
	if shader_material == null:
		push_error("TerrainMapBuilder could not create its terrain ShaderMaterial.")
		return
	shader_material.set_shader_parameter(&"use_control_map", use_control_map and control_map != null)
	if control_map != null:
		shader_material.set_shader_parameter(&"control_map", control_map)
	mesh_instance.material_override = shader_material
	parent.add_child(mesh_instance)
	mesh_instance.set_meta(&"blend_mask_source", "vertex_color_rgba")
	mesh_instance.set_meta(&"blend_subdivisions_per_cell", blend_subdivisions_per_cell)
	if Engine.is_editor_hint():
		mesh_instance.owner = get_tree().edited_scene_root


func _append_blended_cell(surface_tool: SurfaceTool, cell: Vector2i) -> void:
	var center := _cell_to_local_position(cell)
	center.y = terrain_map.get_cell_height(cell)
	var cell_size := terrain_map.cell_size
	var half_size := cell_size * 0.5
	for local_row in range(blend_subdivisions_per_cell):
		var v0 := float(local_row) / float(blend_subdivisions_per_cell)
		var v1 := float(local_row + 1) / float(blend_subdivisions_per_cell)
		for local_column in range(blend_subdivisions_per_cell):
			var u0 := float(local_column) / float(blend_subdivisions_per_cell)
			var u1 := float(local_column + 1) / float(blend_subdivisions_per_cell)
			var p00 := center + Vector3(lerpf(-half_size, half_size, u0), 0.0, lerpf(-half_size, half_size, v0))
			var p01 := center + Vector3(lerpf(-half_size, half_size, u0), 0.0, lerpf(-half_size, half_size, v1))
			var p11 := center + Vector3(lerpf(-half_size, half_size, u1), 0.0, lerpf(-half_size, half_size, v1))
			var p10 := center + Vector3(lerpf(-half_size, half_size, u1), 0.0, lerpf(-half_size, half_size, v0))
			var grid00 := Vector2(float(cell.x) + u0 - 0.5, float(cell.y) + v0 - 0.5)
			var grid01 := Vector2(float(cell.x) + u0 - 0.5, float(cell.y) + v1 - 0.5)
			var grid11 := Vector2(float(cell.x) + u1 - 0.5, float(cell.y) + v1 - 0.5)
			var grid10 := Vector2(float(cell.x) + u1 - 0.5, float(cell.y) + v0 - 0.5)
			_append_surface_vertex(surface_tool, p00, _sample_surface_weights(grid00))
			_append_surface_vertex(surface_tool, p11, _sample_surface_weights(grid11))
			_append_surface_vertex(surface_tool, p01, _sample_surface_weights(grid01))
			_append_surface_vertex(surface_tool, p00, _sample_surface_weights(grid00))
			_append_surface_vertex(surface_tool, p10, _sample_surface_weights(grid10))
			_append_surface_vertex(surface_tool, p11, _sample_surface_weights(grid11))


func _append_surface_vertex(surface_tool: SurfaceTool, vertex: Vector3, weights: Color) -> void:
	var map_width := maxf(float(terrain_map.get_width()) * terrain_map.cell_size, 0.001)
	var map_depth := maxf(float(terrain_map.get_height()) * terrain_map.cell_size, 0.001)
	surface_tool.set_normal(Vector3.UP)
	surface_tool.set_uv(Vector2(vertex.x, vertex.z))
	surface_tool.set_uv2(Vector2(vertex.x / map_width + 0.5, vertex.z / map_depth + 0.5))
	surface_tool.set_color(weights)
	surface_tool.add_vertex(vertex)


func _sample_surface_weights(grid_position: Vector2) -> Color:
	var x0 := floori(grid_position.x)
	var y0 := floori(grid_position.y)
	var fraction_x := smoothstep(0.0, 1.0, grid_position.x - float(x0))
	var fraction_y := smoothstep(0.0, 1.0, grid_position.y - float(y0))
	var weight00 := _weights_for_token(terrain_map.get_token(Vector2i(x0, y0)))
	var weight10 := _weights_for_token(terrain_map.get_token(Vector2i(x0 + 1, y0)))
	var weight01 := _weights_for_token(terrain_map.get_token(Vector2i(x0, y0 + 1)))
	var weight11 := _weights_for_token(terrain_map.get_token(Vector2i(x0 + 1, y0 + 1)))
	return weight00.lerp(weight10, fraction_x).lerp(weight01.lerp(weight11, fraction_x), fraction_y)


func _weights_for_token(token: String) -> Color:
	var channel := material_set.get_channel_for_token(token)
	match channel:
		0:
			return Color(1.0, 0.0, 0.0, 0.0)
		1:
			return Color(0.0, 1.0, 0.0, 0.0)
		2:
			return Color(0.0, 0.0, 1.0, 0.0)
		3:
			return Color(0.0, 0.0, 0.0, 1.0)
	return Color(1.0, 0.0, 0.0, 0.0)


func _find_missing_material_tokens() -> PackedStringArray:
	var missing := PackedStringArray()
	for row in range(terrain_map.get_height()):
		for column in range(terrain_map.get_width()):
			var token := terrain_map.get_token(Vector2i(column, row))
			if token == "V" or material_set.get_channel_for_token(token) >= 0 or missing.has(token):
				continue
			missing.append(token)
	return missing


func _resolve_tile_specification(cell: Vector2i, token: String) -> Dictionary:
	if token == "G":
		return _spec(TerrainTileData.TileCategory.BASE, TerrainTileData.SurfaceType.GRASS, TerrainTileData.TileShape.BASE, 0)
	if token == "P":
		return _resolve_path(cell)

	var grass_directions: Array[int] = []
	for direction_index in range(CARDINAL_DIRECTIONS.size()):
		if terrain_map.get_token(cell + CARDINAL_DIRECTIONS[direction_index]) == "G":
			grass_directions.append(direction_index)
	if grass_directions.is_empty():
		return _spec(TerrainTileData.TileCategory.BASE, TerrainTileData.SurfaceType.DIRT, TerrainTileData.TileShape.BASE, 0)
	if grass_directions.size() == 1:
		return _spec(TerrainTileData.TileCategory.TRANSITION, TerrainTileData.SurfaceType.DIRT, TerrainTileData.TileShape.STRAIGHT, grass_directions[0])
	if grass_directions.size() == 2 and _are_adjacent(grass_directions[0], grass_directions[1]):
		return _spec(TerrainTileData.TileCategory.TRANSITION, TerrainTileData.SurfaceType.DIRT, TerrainTileData.TileShape.CORNER_IN, _corner_rotation(grass_directions))
	if grass_directions.size() >= 3:
		return _spec(TerrainTileData.TileCategory.TRANSITION, TerrainTileData.SurfaceType.DIRT, TerrainTileData.TileShape.CORNER_OUT, _outer_corner_rotation(grass_directions))
	# Opposite grass neighbors require a dedicated channel transition. The
	# prototype falls back to a straight tile and reports the limitation visually.
	return _spec(TerrainTileData.TileCategory.TRANSITION, TerrainTileData.SurfaceType.DIRT, TerrainTileData.TileShape.STRAIGHT, grass_directions[0])


func _resolve_path(cell: Vector2i) -> Dictionary:
	var connections: Array[int] = []
	for direction_index in range(CARDINAL_DIRECTIONS.size()):
		if terrain_map.get_token(cell + CARDINAL_DIRECTIONS[direction_index]) == "P":
			connections.append(direction_index)
	if connections.size() >= 3:
		return _spec(TerrainTileData.TileCategory.PATH, TerrainTileData.SurfaceType.PATH, TerrainTileData.TileShape.CROSS, 0)
	if connections.size() == 2 and _are_adjacent(connections[0], connections[1]):
		return _spec(TerrainTileData.TileCategory.PATH, TerrainTileData.SurfaceType.PATH, TerrainTileData.TileShape.CURVE, _corner_rotation(connections))
	if connections.size() == 2:
		var rotation := 0 if connections.has(0) else 1
		return _spec(TerrainTileData.TileCategory.PATH, TerrainTileData.SurfaceType.PATH, TerrainTileData.TileShape.STRAIGHT, rotation)
	var end_rotation := connections[0] if not connections.is_empty() else 0
	return _spec(TerrainTileData.TileCategory.PATH, TerrainTileData.SurfaceType.PATH, TerrainTileData.TileShape.STRAIGHT, end_rotation)


func _spec(category: int, surface: int, shape: int, rotation: int) -> Dictionary:
	return {"category": category, "surface": surface, "shape": shape, "rotation": posmod(rotation, 4)}


func _are_adjacent(first: int, second: int) -> bool:
	return posmod(first - second, 4) in [1, 3]


func _corner_rotation(directions: Array[int]) -> int:
	for rotation in range(4):
		if directions.has(rotation) and directions.has(posmod(rotation + 1, 4)):
			return rotation
	return directions[0]


func _outer_corner_rotation(grass_directions: Array[int]) -> int:
	for rotation in range(4):
		var dirt_corner_a := posmod(rotation + 2, 4)
		var dirt_corner_b := posmod(rotation + 3, 4)
		if not grass_directions.has(dirt_corner_a) or not grass_directions.has(dirt_corner_b):
			return rotation
	return 0


func _cell_to_local_position(cell: Vector2i) -> Vector3:
	var width := terrain_map.get_width()
	var height := terrain_map.get_height()
	return Vector3(
		(float(cell.x) - float(width - 1) * 0.5) * terrain_map.cell_size,
		0.0,
		(float(cell.y) - float(height - 1) * 0.5) * terrain_map.cell_size
	)


func _build_shared_collision(parent: Node3D) -> void:
	var width_m := float(terrain_map.get_width()) * terrain_map.cell_size
	var depth_m := float(terrain_map.get_height()) * terrain_map.cell_size
	var body := StaticBody3D.new()
	body.name = "GameplayGround"
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	collision.name = "CollisionShape3D"
	if render_mode == RenderMode.BLENDED_GRID_MESH and _generated_surface_mesh != null:
		var terrain_shape := ConcavePolygonShape3D.new()
		terrain_shape.set_faces(_generated_surface_mesh.get_faces())
		collision.shape = terrain_shape
	else:
		var shape := BoxShape3D.new()
		shape.size = Vector3(width_m, 0.12, depth_m)
		collision.shape = shape
		collision.position.y = -0.06
	body.add_child(collision)
	if Engine.is_editor_hint():
		body.owner = get_tree().edited_scene_root
		collision.owner = get_tree().edited_scene_root

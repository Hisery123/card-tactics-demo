@tool
class_name TerrainEdgeBuilder
extends Node3D

const DIRECTIONS: Array[Vector2i] = [
	Vector2i.UP,
	Vector2i.RIGHT,
	Vector2i.DOWN,
	Vector2i.LEFT,
]

@export var terrain_map: TerrainMapData
@export var edge_profile: TerrainEdgeProfile
@export var build_on_ready := true
@export var preview_in_editor := true
@export var generate_collision := true
@export_tool_button("Rebuild Edges") var rebuild_button: Callable = rebuild


func _ready() -> void:
	if build_on_ready and (not Engine.is_editor_hint() or preview_in_editor):
		rebuild.call_deferred()


func rebuild() -> void:
	var old := get_node_or_null("GeneratedEdges")
	if old != null:
		old.free()
	var old_collision := get_node_or_null("EdgeCollision")
	if old_collision != null:
		old_collision.free()
	if terrain_map == null or edge_profile == null:
		push_warning("TerrainEdgeBuilder requires terrain_map and edge_profile.")
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for y in range(terrain_map.get_height()):
		for x in range(terrain_map.get_width()):
			var cell := Vector2i(x, y)
			if terrain_map.get_token(cell) == "V":
				continue
			for direction_index in range(4):
				_append_edge_if_needed(st, cell, direction_index)
	st.generate_normals()
	var mesh := st.commit()
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var instance := MeshInstance3D.new()
	instance.name = "GeneratedEdges"
	instance.mesh = mesh
	instance.material_override = edge_profile.material
	add_child(instance)
	if generate_collision:
		var body := StaticBody3D.new()
		body.name = "EdgeCollision"
		var collision := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(mesh.get_faces())
		collision.shape = shape
		body.add_child(collision)
		add_child(body)
		if Engine.is_editor_hint():
			body.owner = get_tree().edited_scene_root
			collision.owner = get_tree().edited_scene_root
	if Engine.is_editor_hint():
		instance.owner = get_tree().edited_scene_root


func _append_edge_if_needed(st: SurfaceTool, cell: Vector2i, direction_index: int) -> void:
	var neighbor: Vector2i = cell + DIRECTIONS[direction_index]
	var top := terrain_map.get_cell_height(cell) + edge_profile.surface_overlap
	var bottom := terrain_map.get_cell_height(neighbor)
	var is_outer := terrain_map.get_token(neighbor) == "V"
	if is_outer:
		if not edge_profile.generate_outer_boundary:
			return
		bottom = edge_profile.outer_floor_y
	elif not edge_profile.generate_height_cliffs or top - bottom < edge_profile.minimum_cliff_height:
		return
	_append_wall(st, cell, direction_index, top, bottom)


func _append_wall(st: SurfaceTool, cell: Vector2i, direction_index: int, top: float, bottom: float) -> void:
	var center := _cell_center(cell)
	var half := terrain_map.cell_size * 0.5
	var a: Vector3
	var b: Vector3
	match direction_index:
		0:
			a = center + Vector3(-half, 0.0, -half)
			b = center + Vector3(half, 0.0, -half)
		1:
			a = center + Vector3(half, 0.0, -half)
			b = center + Vector3(half, 0.0, half)
		2:
			a = center + Vector3(half, 0.0, half)
			b = center + Vector3(-half, 0.0, half)
		_:
			a = center + Vector3(-half, 0.0, half)
			b = center + Vector3(-half, 0.0, -half)
	var at := Vector3(a.x, top, a.z)
	var bt := Vector3(b.x, top, b.z)
	var ab := Vector3(a.x, bottom, a.z)
	var bb := Vector3(b.x, bottom, b.z)
	_add_vertex(st, at, Vector2(0.0, 0.0))
	_add_vertex(st, ab, Vector2(0.0, top - bottom))
	_add_vertex(st, bb, Vector2(1.0, top - bottom))
	_add_vertex(st, at, Vector2(0.0, 0.0))
	_add_vertex(st, bb, Vector2(1.0, top - bottom))
	_add_vertex(st, bt, Vector2(1.0, 0.0))


func _add_vertex(st: SurfaceTool, vertex: Vector3, uv: Vector2) -> void:
	st.set_uv(uv)
	st.add_vertex(vertex)


func _cell_center(cell: Vector2i) -> Vector3:
	return Vector3(
		(float(cell.x) - float(terrain_map.get_width() - 1) * 0.5) * terrain_map.cell_size,
		0.0,
		(float(cell.y) - float(terrain_map.get_height() - 1) * 0.5) * terrain_map.cell_size
	)

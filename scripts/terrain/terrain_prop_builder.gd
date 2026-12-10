@tool
class_name TerrainPropBuilder
extends Node3D

@export var terrain_map: TerrainMapData
@export var prop_map: TerrainPropMapData
@export var build_on_ready := true
@export var preview_in_editor := true
@export_tool_button("Rebuild Props") var rebuild_button: Callable = rebuild


func _ready() -> void:
	if build_on_ready and (not Engine.is_editor_hint() or preview_in_editor):
		rebuild.call_deferred()


func rebuild() -> void:
	var old := get_node_or_null("GeneratedProps")
	if old != null:
		old.free()
	if terrain_map == null or prop_map == null:
		push_warning("TerrainPropBuilder requires terrain_map and prop_map.")
		return
	var errors := prop_map.validate(terrain_map)
	if not errors.is_empty():
		for error in errors:
			push_error(error)
		return
	var root := Node3D.new()
	root.name = "GeneratedProps"
	add_child(root)
	if Engine.is_editor_hint():
		root.owner = get_tree().edited_scene_root
	for index in range(prop_map.placements.size()):
		var placement := prop_map.placements[index] as TerrainPropPlacement
		if placement != null:
			_build_placement(root, placement, index)


func _build_placement(parent: Node3D, placement: TerrainPropPlacement, index: int) -> void:
	var instance := placement.definition.scene.instantiate() as Node3D
	if instance == null:
		push_error("Prop %s must have a Node3D scene root." % placement.definition.prop_id)
		return
	instance.name = "%s_%03d" % [placement.definition.prop_id, index]
	parent.add_child(instance)
	var center := _cell_center(placement.cell)
	center.y = terrain_map.get_cell_height(placement.cell)
	instance.position = center + placement.local_offset
	instance.rotation.y = -float(placement.quarter_turns) * PI * 0.5 - deg_to_rad(placement.yaw_degrees)
	instance.scale = Vector3.ONE * placement.uniform_scale
	instance.set_meta(&"prop_id", placement.definition.prop_id)
	instance.set_meta(&"blocks_movement", placement.definition.blocks_movement)
	if Engine.is_editor_hint():
		instance.owner = get_tree().edited_scene_root


func _cell_center(cell: Vector2i) -> Vector3:
	return Vector3(
		(float(cell.x) - float(terrain_map.get_width() - 1) * 0.5) * terrain_map.cell_size,
		0.0,
		(float(cell.y) - float(terrain_map.get_height() - 1) * 0.5) * terrain_map.cell_size
	)

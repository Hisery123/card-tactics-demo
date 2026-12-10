class_name TargetingController3D
extends Node3D


signal aim_state_changed(state: Dictionary)
signal targeting_cancelled

const BASIC_MOVE: CardData = preload("res://cards/basic_move.tres")
const BASIC_ATTACK: CardData = preload("res://cards/basic_attack.tres")
const EZ_Q: CardData = preload("res://cards/ez_q.tres")
const CIRCLE_SEGMENTS: int = 64
const DIRECTION_EPSILON: float = 0.001

@export var camera_path: NodePath
@export var caster_path: NodePath
@export var debug_enemy_path: NodePath
@export var target_marker_path: NodePath
@export var ray_length: float = 1000.0
@export_flags_3d_physics var ground_collision_mask: int = 1
@export_flags_3d_physics var unit_collision_mask: int = 4
@export var debug_targeting_hotkeys: bool = false

var current_card: CardData
var caster: Node3D
var planning_origin_3d: Vector3 = Vector3.ZERO
var world_mouse_position: Vector3 = Vector3.ZERO
var has_world_mouse_position: bool = false
var target_unit: Node3D
var direction_3d: Vector3 = Vector3.FORWARD
var distance: float = 0.0
var range_distance: float = 0.0
var in_range: bool = false
var target_position_3d: Vector3 = Vector3.ZERO
var has_valid_target_position_3d: bool = false
var aim_state: Dictionary = {
	"active": false
}
var targeting_enabled: bool = true

@onready var camera: Camera3D = get_node(camera_path)
@onready var debug_caster: Node3D = get_node(caster_path)
@onready var debug_enemy: Node3D = get_node(debug_enemy_path)
@onready var target_marker: Node3D = get_node(target_marker_path)
@onready var range_indicator: MeshInstance3D = $RangeIndicator3D
@onready var direction_indicator: MeshInstance3D = $DirectionIndicator3D

var _range_mesh := ImmediateMesh.new()
var _direction_mesh := ImmediateMesh.new()
var _marker_hidden_after_cancel: bool = false


func _ready() -> void:
	range_indicator.mesh = _range_mesh
	direction_indicator.mesh = _direction_mesh
	range_indicator.visible = false
	direction_indicator.visible = false
	target_marker.visible = false


func _process(_delta: float) -> void:
	_update_world_mouse(get_viewport().get_mouse_position())

	if not is_targeting():
		_update_idle_marker()
		return

	_update_targeting_state()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			var was_targeting := is_targeting()
			cancel_targeting()
			if was_targeting:
				get_viewport().set_input_as_handled()
			return

		if not debug_targeting_hotkeys:
			return

		# DEBUG ONLY: 正式流程由HandManager/CardView调用begin_targeting。
		match event.keycode:
			KEY_1:
				begin_targeting(BASIC_MOVE, debug_caster)
				get_viewport().set_input_as_handled()
			KEY_2:
				begin_targeting(BASIC_ATTACK, debug_caster)
				get_viewport().set_input_as_handled()
			KEY_3:
				begin_targeting(EZ_Q, debug_caster)
				get_viewport().set_input_as_handled()

func begin_targeting(
	card_data: CardData,
	caster_node: Node3D,
	planning_origin: Variant = null
) -> void:
	if not targeting_enabled:
		return

	if card_data == null or caster_node == null:
		cancel_targeting()
		return

	current_card = card_data
	caster = caster_node
	planning_origin_3d = (
		caster_node.global_position
		if planning_origin == null
		else planning_origin as Vector3
	)
	target_unit = null
	direction_3d = Vector3.FORWARD
	distance = 0.0
	in_range = false
	has_valid_target_position_3d = false
	_marker_hidden_after_cancel = false
	range_distance = _get_world_range(card_data)

	_draw_range_circle(range_distance)
	range_indicator.visible = (
		card_data.targeting_type == CardData.TargetingType.POSITION
		or card_data.targeting_type == CardData.TargetingType.UNIT
		or card_data.targeting_type == CardData.TargetingType.AREA
	)
	direction_indicator.visible = (
		card_data.targeting_type == CardData.TargetingType.DIRECTION
	)
	_update_targeting_state()


func cancel_targeting() -> void:
	var was_targeting := is_targeting()
	current_card = null
	caster = null
	planning_origin_3d = Vector3.ZERO
	target_unit = null
	has_world_mouse_position = false
	distance = 0.0
	range_distance = 0.0
	in_range = false
	target_position_3d = Vector3.ZERO
	has_valid_target_position_3d = false
	range_indicator.visible = false
	direction_indicator.visible = false
	target_marker.visible = false
	_marker_hidden_after_cancel = true
	_set_aim_state({"active": false})
	if was_targeting:
		targeting_cancelled.emit()


func is_targeting() -> bool:
	return current_card != null and is_instance_valid(caster)


func get_aim_state() -> Dictionary:
	return aim_state.duplicate(true)


func set_targeting_enabled(enabled: bool) -> void:
	targeting_enabled = enabled
	if not targeting_enabled:
		cancel_targeting()


func refresh_targeting(screen_position: Vector2) -> void:
	_update_world_mouse(screen_position)
	if is_targeting():
		_update_targeting_state()


func has_target_position_3d() -> bool:
	return has_valid_target_position_3d


func get_target_position_3d() -> Vector3:
	return target_position_3d


func get_planning_origin_3d() -> Vector3:
	return planning_origin_3d


func get_raw_aim_world_position_3d() -> Vector3:
	return world_mouse_position


func get_aim_direction_3d() -> Vector3:
	return direction_3d


func get_aim_requested_distance() -> float:
	return distance


func get_ground_hit(screen_position: Vector2) -> Dictionary:
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_end := (
		ray_origin
		+ camera.project_ray_normal(screen_position) * ray_length
	)
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		ground_collision_mask
	)
	return get_world_3d().direct_space_state.intersect_ray(query)


func get_ground_position(screen_position: Vector2) -> Variant:
	_marker_hidden_after_cancel = false
	var hit := get_ground_hit(screen_position)
	if hit.is_empty():
		return null

	return hit["position"] as Vector3


func _update_world_mouse(screen_position: Vector2) -> void:
	var ground_hit := get_ground_hit(screen_position)
	has_world_mouse_position = not ground_hit.is_empty()
	if has_world_mouse_position:
		world_mouse_position = ground_hit["position"]


func _update_idle_marker() -> void:
	if _marker_hidden_after_cancel or not has_world_mouse_position:
		target_marker.visible = false
		return

	_set_marker_position(world_mouse_position)


func _update_targeting_state() -> void:
	if not has_world_mouse_position:
		target_marker.visible = false
		target_unit = null
		return

	_update_indicator_origin()

	match current_card.targeting_type:
		CardData.TargetingType.POSITION:
			_update_position_targeting()
		CardData.TargetingType.UNIT:
			_update_unit_targeting()
		CardData.TargetingType.DIRECTION:
			_update_direction_targeting()
		CardData.TargetingType.AREA:
			_update_position_targeting()
		_:
			_set_aim_state({"active": false})


func _update_position_targeting() -> void:
	var offset := _flat_offset(planning_origin_3d, world_mouse_position)
	distance = offset.length()
	in_range = distance <= range_distance
	if distance > DIRECTION_EPSILON:
		direction_3d = offset.normalized()
	var effective_position := world_mouse_position

	if (
		current_card.cast_target_policy
		== CardData.CastTargetPolicy.POSITION_CLAMPED
		and range_distance > 0.0
		and not in_range
		and distance > DIRECTION_EPSILON
	):
		var clamped_offset := offset.normalized() * range_distance
		effective_position = Vector3(
			planning_origin_3d.x + clamped_offset.x,
			world_mouse_position.y,
			planning_origin_3d.z + clamped_offset.z
		)

	_set_marker_position(effective_position)
	target_position_3d = effective_position
	has_valid_target_position_3d = true
	var normalized_offset := _normalized_preview_offset(
		_flat_offset(planning_origin_3d, effective_position)
	)
	_set_active_aim_state(normalized_offset, normalized_offset.normalized())


func _update_unit_targeting() -> void:
	target_unit = _get_hovered_unit(get_viewport().get_mouse_position())
	var aim_position := world_mouse_position
	if is_instance_valid(target_unit):
		aim_position = target_unit.global_position

	var offset := _flat_offset(planning_origin_3d, aim_position)
	distance = offset.length()
	in_range = distance <= range_distance
	var normalized_offset := _normalized_preview_offset(offset)
	_set_marker_position(world_mouse_position)
	_set_active_aim_state(normalized_offset, normalized_offset.normalized())


func _update_direction_targeting() -> void:
	var offset := _flat_offset(planning_origin_3d, world_mouse_position)
	distance = offset.length()
	in_range = distance <= range_distance

	if distance > DIRECTION_EPSILON:
		direction_3d = offset.normalized()

	_draw_direction_line(direction_3d, range_distance)
	_set_marker_position(world_mouse_position)
	var preview_direction := Vector2(direction_3d.x, direction_3d.z)
	if preview_direction.length() <= DIRECTION_EPSILON:
		preview_direction = Vector2.UP
	else:
		preview_direction = preview_direction.normalized()
	_set_active_aim_state(preview_direction, preview_direction)


func _get_hovered_unit(screen_position: Vector2) -> Node3D:
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_end := (
		ray_origin
		+ camera.project_ray_normal(screen_position) * ray_length
	)
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		unit_collision_mask
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null

	var collider := hit.get("collider") as Node3D
	if not is_instance_valid(collider) or not is_instance_valid(caster):
		return null
	if (
		not collider.has_method("get_team_id")
		or not caster.has_method("get_team_id")
	):
		return null
	if int(collider.call("get_team_id")) == int(caster.call("get_team_id")):
		return null
	if collider.has_method("is_alive") and not bool(collider.call("is_alive")):
		return null
	return collider


func _flat_offset(from_position: Vector3, to_position: Vector3) -> Vector3:
	return Vector3(
		to_position.x - from_position.x,
		0.0,
		to_position.z - from_position.z
	)


func _normalized_preview_offset(offset: Vector3) -> Vector2:
	if range_distance <= DIRECTION_EPSILON:
		return Vector2.ZERO

	var preview_offset := Vector2(offset.x, offset.z) / range_distance
	if preview_offset.length() > 1.0:
		preview_offset = preview_offset.normalized()
	return preview_offset


func _set_active_aim_state(
	normalized_offset: Vector2,
	preview_direction: Vector2
) -> void:
	_set_aim_state({
		"active": true,
		"targeting_type": int(current_card.targeting_type),
		"normalized_offset": normalized_offset,
		"direction": preview_direction,
		"in_range": in_range,
		"range_distance": range_distance,
		"planning_origin_3d": planning_origin_3d,
		"raw_aim_world_position_3d": world_mouse_position,
		"aim_direction_3d": direction_3d,
		"aim_requested_distance": distance,
		"effective_target_position_3d": target_position_3d,
		"target_unit": target_unit,
	})


func _set_aim_state(new_state: Dictionary) -> void:
	if aim_state == new_state:
		return

	aim_state = new_state.duplicate(true)
	aim_state_changed.emit(aim_state.duplicate(true))


func _get_world_range(card_data: CardData) -> float:
	var card_range := card_data.range_distance
	if (
		card_data.targeting_type == CardData.TargetingType.POSITION
		and card_data.move_distance > 0.0
	):
		card_range = card_data.move_distance
	return CardSpatial3D.card_distance_to_world(card_range)


func _update_indicator_origin() -> void:
	var ground_y := _get_ground_y_below(planning_origin_3d) + 0.05
	range_indicator.global_position = Vector3(
		planning_origin_3d.x,
		ground_y,
		planning_origin_3d.z
	)
	direction_indicator.global_position = range_indicator.global_position


func _get_ground_y_below(world_position: Vector3) -> float:
	var ray_start := world_position + Vector3.UP * 10.0
	var ray_end := world_position + Vector3.DOWN * 100.0
	var query := PhysicsRayQueryParameters3D.create(
		ray_start,
		ray_end,
		ground_collision_mask
	)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return world_position.y
	return float((hit["position"] as Vector3).y)


func _set_marker_position(marker_position: Vector3) -> void:
	target_marker.global_position = marker_position + Vector3.UP * 0.04
	target_marker.visible = true


func _draw_range_circle(radius: float) -> void:
	_range_mesh.clear_surfaces()
	if radius <= DIRECTION_EPSILON:
		return

	_range_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for index in range(CIRCLE_SEGMENTS + 1):
		var angle := TAU * float(index) / float(CIRCLE_SEGMENTS)
		_range_mesh.surface_add_vertex(
			Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		)
	_range_mesh.surface_end()


func _draw_direction_line(line_direction: Vector3, line_length: float) -> void:
	_direction_mesh.clear_surfaces()
	if line_length <= DIRECTION_EPSILON:
		return

	_direction_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	_direction_mesh.surface_add_vertex(Vector3.ZERO)
	_direction_mesh.surface_add_vertex(line_direction * line_length)
	_direction_mesh.surface_end()

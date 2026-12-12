class_name WorldUnitInteraction3D
extends Node

const CombatantTeams3D = preload("res://scripts/combatant_teams_3d.gd")
const SOURCE_HOVER: StringName = &"world_hover"
const SOURCE_SELECTED: StringName = &"human_selected"
const SOURCE_TARGETING: StringName = &"targeting_preview"
const SOURCE_LOCKED: StringName = &"locked_target"

@export var camera_path: NodePath
@export var targeting_controller_path: NodePath
@export var battle_ui_path: NodePath
@export var combatant_paths: Array[NodePath] = []
@export_flags_3d_physics var unit_collision_mask: int = 6
@export var ray_length: float = 1000.0

@onready var camera: Camera3D = get_node(camera_path)
@onready var targeting_controller: TargetingController3D = get_node(targeting_controller_path)
@onready var battle_ui: BattleUI25D = get_node(battle_ui_path)

var combatants: Array[Node3D] = []
var hovered_combatant: Node3D
var selected_combatant: Node3D


func _ready() -> void:
	for path in combatant_paths:
		var combatant := get_node(path) as Node3D
		if combatant != null:
			combatants.append(combatant)
	targeting_controller.aim_state_changed.connect(_on_aim_state_changed)
	targeting_controller.targeting_cancelled.connect(_on_targeting_cancelled)
	call_deferred(&"_sync_selected_from_ui")


func register_combatant(combatant: Node3D) -> void:
	if combatant != null and not combatants.has(combatant):
		combatants.append(combatant)


func _process(_delta: float) -> void:
	if targeting_controller.is_targeting():
		_clear_hover()
		return
	var next_hover := _pick_combatant(get_viewport().get_mouse_position())
	if next_hover != null and not _is_player_team(next_hover):
		next_hover = null
	_set_hovered(next_hover)


func _unhandled_input(event: InputEvent) -> void:
	if targeting_controller.is_targeting():
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var clicked := _pick_combatant(event.position)
		if clicked != null and _is_player_team(clicked) and _is_alive(clicked):
			battle_ui.set_selected_human_combatant(clicked)
			get_viewport().set_input_as_handled()


func set_selected_combatant(combatant: Node3D) -> void:
	if selected_combatant == combatant:
		return
	_set_source(selected_combatant, SOURCE_SELECTED, UnitHighlight3D.HighlightState.NONE, false)
	selected_combatant = combatant
	_set_source(selected_combatant, SOURCE_SELECTED, UnitHighlight3D.HighlightState.ALLY_SELECTED, true)
	refresh_locked_targets()


func refresh_locked_targets() -> void:
	_clear_source_from_all(SOURCE_LOCKED)
	if battle_ui == null:
		return
	var controller := battle_ui.get_selected_planning_controller()
	if controller == null:
		return
	for command in controller.get_beat_commands(0):
		if command != null and command.card_data != null and command.card_data.effect_type == CardData.EffectType.LOCKED_ATTACK and command.is_target_valid():
			_set_source(command.target_unit as Node3D, SOURCE_LOCKED, UnitHighlight3D.HighlightState.LOCKED_TARGET, true)


func _on_aim_state_changed(state: Dictionary) -> void:
	_clear_source_from_all(SOURCE_TARGETING)
	if not bool(state.get("active", false)) or targeting_controller.current_card == null:
		return
	var card := targeting_controller.current_card
	if card.targeting_type == CardData.TargetingType.UNIT:
		var target := targeting_controller.target_unit
		if is_instance_valid(target):
			_set_source(target, SOURCE_TARGETING, UnitHighlight3D.HighlightState.ENEMY_HOVER, true)
		return
	if card.targeting_type != CardData.TargetingType.DIRECTION or card.effect_type != CardData.EffectType.PROJECTILE:
		return
	var origin := targeting_controller.get_planning_origin_3d()
	var direction := targeting_controller.get_aim_direction_3d()
	var range_world := CardSpatial3D.card_distance_to_world(card.range_distance)
	var projectile_radius := CardSpatial3D.card_width_to_world(card.projectile_width) * 0.5
	var projectile_count := maxi(card.projectile_count, 1)
	var predicted_targets: Array[Node3D] = []
	for index in range(projectile_count):
		var angle := 0.0
		if projectile_count > 1:
			angle = -card.spread_angle_total * 0.5 + card.spread_angle_total * float(index) / float(projectile_count - 1)
		var ray_direction := direction.rotated(Vector3.UP, deg_to_rad(angle)).normalized()
		var first_target := _find_first_target_on_segment(origin, ray_direction, range_world, projectile_radius)
		if first_target != null and not predicted_targets.has(first_target):
			predicted_targets.append(first_target)
	for target in predicted_targets:
		_set_source(target, SOURCE_TARGETING, UnitHighlight3D.HighlightState.PREDICTED_HIT, true)


func _find_first_target_on_segment(
	origin: Vector3,
	direction: Vector3,
	max_distance: float,
	projectile_radius: float
) -> Node3D:
	var first_target: Node3D
	var first_distance := INF
	var caster := targeting_controller.caster
	for combatant in combatants:
		if combatant == caster or not _is_alive(combatant) or not _is_enemy_of(combatant, caster):
			continue
		var flat_offset := Vector3(combatant.global_position.x - origin.x, 0.0, combatant.global_position.z - origin.z)
		var projected_distance := flat_offset.dot(direction)
		if projected_distance < 0.0 or projected_distance > max_distance:
			continue
		var closest_offset := flat_offset - direction * projected_distance
		var hit_radius := projectile_radius + _get_highlight_radius(combatant)
		if closest_offset.length() <= hit_radius and projected_distance < first_distance:
			first_target = combatant
			first_distance = projected_distance
	return first_target


func _pick_combatant(screen_position: Vector2) -> Node3D:
	var origin := camera.project_ray_origin(screen_position)
	var end := origin + camera.project_ray_normal(screen_position) * ray_length
	var query := PhysicsRayQueryParameters3D.create(origin, end, unit_collision_mask)
	var hit := camera.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null
	var collider := hit.get("collider") as Node3D
	return collider if combatants.has(collider) else null


func _set_hovered(combatant: Node3D) -> void:
	if hovered_combatant == combatant:
		return
	_clear_hover()
	hovered_combatant = combatant
	_set_source(hovered_combatant, SOURCE_HOVER, UnitHighlight3D.HighlightState.ALLY_HOVER, true)


func _clear_hover() -> void:
	_set_source(hovered_combatant, SOURCE_HOVER, UnitHighlight3D.HighlightState.NONE, false)
	hovered_combatant = null


func _on_targeting_cancelled() -> void:
	_clear_source_from_all(SOURCE_TARGETING)


func _clear_source_from_all(source: StringName) -> void:
	for combatant in combatants:
		var highlight := _get_highlight(combatant)
		if highlight != null:
			highlight.clear_highlight_source(source)


func _set_source(combatant: Node3D, source: StringName, state: int, enabled: bool) -> void:
	if not is_instance_valid(combatant):
		return
	var highlight := _get_highlight(combatant)
	if highlight != null:
		highlight.set_highlight_source(source, state, enabled)


func _get_highlight(combatant: Node3D) -> UnitHighlight3D:
	return combatant.get_node_or_null("UnitHighlight3D") as UnitHighlight3D


func _get_highlight_radius(combatant: Node3D) -> float:
	var highlight := _get_highlight(combatant)
	return 0.55 if highlight == null else highlight.get_collision_radius()


func _is_player_team(combatant: Node) -> bool:
	return combatant.has_method("get_team_id") and int(combatant.call("get_team_id")) == CombatantTeams3D.PLAYER


func _is_enemy_of(a: Node, b: Node) -> bool:
	return is_instance_valid(a) and is_instance_valid(b) and a.has_method("get_team_id") and b.has_method("get_team_id") and int(a.call("get_team_id")) != int(b.call("get_team_id"))


func _is_alive(combatant: Node) -> bool:
	return is_instance_valid(combatant) and combatant.has_method("is_alive") and bool(combatant.call("is_alive"))


func _sync_selected_from_ui() -> void:
	set_selected_combatant(battle_ui.get_selected_human_combatant())

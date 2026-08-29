class_name EnemyAIController3D
extends Node

signal plans_changed

enum AIProfile { MELEE, RANGED, CONTROLLER }

const BEAT_COUNT: int = 2
const ACTIVE_BEAT_COUNT: int = 1

@export var enemy_path: NodePath
@export var player_paths: Array[NodePath] = []
@export var profile: AIProfile = AIProfile.MELEE
@export var move_card: CardData
@export var attack_card: CardData
@export var volley_card: CardData
@export var cocoon_card: CardData

@onready var enemy: Enemy25D = get_node(enemy_path)

var player_combatants: Array[Player25D] = []
var enemy_beat_plans: Array[ActionBeatPlan] = []
var plans_locked: bool = false


func _ready() -> void:
	for path in player_paths:
		var combatant := get_node(path) as Player25D
		if combatant != null:
			player_combatants.append(combatant)
	_ensure_plans()


func plan_round() -> void:
	if plans_locked:
		return
	clear_plans(false)
	var target := _get_nearest_alive_player()
	if not _is_alive(enemy) or target == null:
		plans_changed.emit()
		return
	var plan := enemy_beat_plans[0]
	match profile:
		AIProfile.MELEE:
			_add_melee_primary(plan, target)
		AIProfile.RANGED:
			_add_direction_command(plan, volley_card, target)
			_add_melee_primary(plan, target)
		AIProfile.CONTROLLER:
			_add_direction_command(plan, cocoon_card, target)
	plans_changed.emit()


func _add_melee_primary(plan: ActionBeatPlan, target: Player25D) -> void:
	var distance := _flat_distance(enemy.global_position, target.global_position)
	var attack_range := 0.0
	if attack_card != null:
		attack_range = CardSpatial3D.card_distance_to_world(attack_card.range_distance)
	var command: CardCommand
	if attack_card != null and distance <= attack_range:
		command = _create_attack_command(target)
	else:
		command = _create_move_command(target)
	if command != null:
		plan.add_command(command)


func _add_direction_command(plan: ActionBeatPlan, card_data: CardData, target: Player25D) -> void:
	if card_data == null:
		return
	var origin := enemy.global_position
	var command := CardCommand.create(card_data, enemy, 0)
	command.set_aim_intent_3d(origin, target.global_position)
	if command.get_aim_direction_3d().length() <= 0.001:
		return
	command.set_direction_target_3d(command.get_aim_direction_3d())
	command.set_frozen_aim({
		"active": true,
		"planning_origin_3d": origin,
		"raw_aim_world_position_3d": target.global_position,
		"aim_direction_3d": command.get_aim_direction_3d(),
		"aim_requested_distance": command.aim_requested_distance,
	})
	command.commit()
	plan.add_command(command)


func _create_move_command(target: Player25D) -> CardCommand:
	if move_card == null:
		return null
	var origin := enemy.global_position
	var raw_target := target.global_position
	var offset := Vector3(raw_target.x - origin.x, 0.0, raw_target.z - origin.z)
	if offset.length() <= 0.001:
		return null
	var max_distance := CardSpatial3D.card_distance_to_world(move_card.move_distance)
	var distance := minf(offset.length(), max_distance)
	var planned_target := origin + offset.normalized() * distance
	planned_target.y = origin.y
	var command := CardCommand.create(move_card, enemy, 0)
	command.set_aim_intent_3d(origin, raw_target)
	command.set_position_target_3d(planned_target)
	command.set_frozen_aim({"active": true, "planning_origin_3d": origin, "target_position_3d": planned_target})
	command.commit()
	return command


func _create_attack_command(target: Player25D) -> CardCommand:
	if attack_card == null or not _is_alive(target):
		return null
	var command := CardCommand.create(attack_card, enemy, 0)
	command.set_unit_target(target)
	command.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	command.set_frozen_aim({"active": true, "target_unit": target})
	command.commit()
	return command


func _get_nearest_alive_player() -> Player25D:
	var nearest: Player25D
	var nearest_distance := INF
	for candidate in player_combatants:
		if not _is_alive(candidate):
			continue
		var distance := _flat_distance(enemy.global_position, candidate.global_position)
		if distance < nearest_distance:
			nearest = candidate
			nearest_distance = distance
	return nearest


func _is_alive(combatant: Node) -> bool:
	return is_instance_valid(combatant) and combatant.has_method("is_alive") and bool(combatant.call("is_alive"))


func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()


func get_beat_plan(index: int) -> ActionBeatPlan:
	_ensure_plans()
	if index < 0 or index >= enemy_beat_plans.size():
		return null
	return enemy_beat_plans[index]


func clear_plans(emit_change: bool = true) -> void:
	if not plans_locked:
		_clear_plans(true, emit_change)


func clear_resolved_plans() -> void:
	_clear_plans(false, true)


func _clear_plans(cancel_commands: bool, emit_change: bool) -> void:
	_ensure_plans()
	for plan in enemy_beat_plans:
		if cancel_commands:
			for command in plan.get_commands():
				command.cancel()
		plan.clear()
	if emit_change:
		plans_changed.emit()


func set_plans_locked(locked: bool) -> void:
	plans_locked = locked


func get_plan_summary() -> String:
	var names: PackedStringArray = []
	for command in enemy_beat_plans[0].get_commands():
		names.append(command.get_display_name())
	return "%s：%s" % [enemy.combatant_label, "空" if names.is_empty() else " → ".join(names)]


func _ensure_plans() -> void:
	if enemy_beat_plans.size() == BEAT_COUNT:
		return
	enemy_beat_plans.clear()
	for index in range(BEAT_COUNT):
		enemy_beat_plans.append(ActionBeatPlan.new(index))

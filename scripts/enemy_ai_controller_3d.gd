class_name EnemyAIController3D
extends Node


signal plans_changed

const BEAT_COUNT: int = 2

@export var enemy_path: NodePath = NodePath("../Enemy3D")
@export var player_path: NodePath = NodePath("../Player3D")
@export var move_card: CardData
@export var attack_card: CardData
@export var projectile_card: CardData

@onready var enemy: Enemy25D = get_node(enemy_path)
@onready var player: Player25D = get_node(player_path)

var enemy_beat_plans: Array[ActionBeatPlan] = []


func _ready() -> void:
	_ensure_plans()


func plan_round() -> void:
	clear_plans(false)
	if (
		not is_instance_valid(enemy)
		or not is_instance_valid(player)
		or enemy.is_defeated()
	):
		plans_changed.emit()
		return

	var predicted_origin := enemy.global_position
	var visible_player_position := player.global_position
	var attack_range := _get_attack_range_world()

	for beat_index in range(BEAT_COUNT):
		var distance := _flat_distance(
			predicted_origin,
			visible_player_position
		)
		var command: CardCommand
		if attack_card != null and distance <= attack_range:
			command = _create_attack_command(beat_index)
		else:
			command = _create_move_command(
				beat_index,
				predicted_origin,
				visible_player_position
			)

		if command == null:
			continue
		enemy_beat_plans[beat_index].add_command(command)
		if (
			command.card_data.effect_type == CardData.EffectType.MOVE
			and command.has_target_position
		):
			predicted_origin = command.get_target_position_3d()

	_print_plan()
	plans_changed.emit()


func _create_move_command(
	beat_index: int,
	origin: Vector3,
	visible_player_position: Vector3
) -> CardCommand:
	if move_card == null:
		return null
	var offset := Vector3(
		visible_player_position.x - origin.x,
		0.0,
		visible_player_position.z - origin.z
	)
	if offset.length() <= 0.001:
		return null
	var max_distance := CardSpatial3D.card_distance_to_world(
		move_card.move_distance
	)
	var travel_distance := minf(offset.length(), max_distance)
	var target := Vector3(
		origin.x + offset.normalized().x * travel_distance,
		origin.y,
		origin.z + offset.normalized().z * travel_distance
	)
	var command := CardCommand.create(move_card, enemy, beat_index)
	command.set_position_target_3d(target)
	command.set_frozen_aim({
		"active": true,
		"origin_3d": origin,
		"target_position_3d": target,
	})
	command.commit()
	return command


func _create_attack_command(beat_index: int) -> CardCommand:
	if attack_card == null or not is_instance_valid(player):
		return null
	var command := CardCommand.create(attack_card, enemy, beat_index)
	command.set_unit_target(player)
	command.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	command.set_frozen_aim({
		"active": true,
		"target_unit": player,
	})
	command.commit()
	return command


func _get_attack_range_world() -> float:
	if attack_card == null:
		return 0.0
	return CardSpatial3D.card_distance_to_world(
		attack_card.range_distance
	)


func _flat_distance(from: Vector3, to: Vector3) -> float:
	return Vector2(from.x - to.x, from.z - to.z).length()


func get_beat_plan(index: int) -> ActionBeatPlan:
	_ensure_plans()
	if index < 0 or index >= enemy_beat_plans.size():
		return null
	return enemy_beat_plans[index]


func get_all_plans() -> Array[ActionBeatPlan]:
	_ensure_plans()
	return enemy_beat_plans.duplicate()


func clear_plans(emit_change: bool = true) -> void:
	_ensure_plans()
	for plan in enemy_beat_plans:
		for command in plan.get_commands():
			command.cancel()
		plan.clear()
	if emit_change:
		plans_changed.emit()


func get_plan_summary() -> String:
	_ensure_plans()
	var parts: PackedStringArray = []
	for index in range(BEAT_COUNT):
		var commands := enemy_beat_plans[index].get_commands()
		var description := "空"
		if not commands.is_empty():
			description = commands[0].get_display_name()
		parts.append("拍%d：%s" % [index + 1, description])
	return "Enemy计划｜" + "  ".join(parts)


func _ensure_plans() -> void:
	if enemy_beat_plans.size() == BEAT_COUNT:
		return
	enemy_beat_plans.clear()
	for index in range(BEAT_COUNT):
		enemy_beat_plans.append(ActionBeatPlan.new(index))


func _print_plan() -> void:
	print("Enemy plan:")
	for index in range(BEAT_COUNT):
		var commands := enemy_beat_plans[index].get_commands()
		if commands.is_empty():
			print("Beat %d: EMPTY" % (index + 1))
			continue
		var command := commands[0]
		if command.card_data.effect_type == CardData.EffectType.MOVE:
			print("Beat %d: MOVE -> %s" % [
				index + 1,
				str(command.target_position_3d)
			])
		else:
			print("Beat %d: LOCKED_ATTACK -> Player3D" % (index + 1))

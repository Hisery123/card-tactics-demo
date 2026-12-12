class_name PlanningController3D
extends Node


signal command_planned(beat_index: int, command: CardCommand)
signal command_removed(beat_index: int, command: CardCommand)
signal planning_cleared
signal plan_validity_changed(is_valid: bool, reason: String)

const BEAT_COUNT: int = 2
const ACTIVE_BEAT_COUNT: int = 1

var beat_plans: Array[ActionBeatPlan] = []
var planning_locked: bool = false
## Set by the UI / tests so ability rules (cooldowns, resources) can reject cards.
var planning_caster: Node3D
var ability_system: AbilitySystem


func _ready() -> void:
	if beat_plans.is_empty():
		for index in range(BEAT_COUNT):
			beat_plans.append(ActionBeatPlan.new(index))


func confirm_targeting(
	card_data: CardData,
	caster: Node3D,
	targeting_controller: TargetingController3D
) -> CardCommand:
	if (
		card_data == null
		or caster == null
		or targeting_controller == null
		or not targeting_controller.is_targeting()
		or planning_locked
		or not can_plan_card(card_data)
	):
		return null

	var aim_state := targeting_controller.get_aim_state()
	if not bool(aim_state.get("active", false)):
		return null

	var command := CardCommand.create(card_data, caster, 0)
	command.set_aim_intent_3d(
		targeting_controller.get_planning_origin_3d(),
		targeting_controller.get_raw_aim_world_position_3d()
	)
	if not _apply_target(command, card_data, targeting_controller):
		return null
	command.set_frozen_aim(aim_state.duplicate(true))
	command.commit()
	if not beat_plans[0].add_command(command):
		return null

	command_planned.emit(0, command)
	_emit_validity()
	return command


func _apply_target(
	command: CardCommand,
	card_data: CardData,
	targeting_controller: TargetingController3D
) -> bool:
	match card_data.targeting_type:
		CardData.TargetingType.POSITION:
			if not targeting_controller.has_target_position_3d():
				return false
			command.set_position_target_3d(
				targeting_controller.get_target_position_3d()
			)
			return true
		CardData.TargetingType.UNIT:
			var unit := targeting_controller.target_unit
			if not is_instance_valid(unit):
				return false
			command.set_unit_target(unit)
			command.spatial_mode = CardCommand.SpatialMode.SPACE_3D
			return true
		CardData.TargetingType.DIRECTION:
			var direction := command.get_aim_direction_3d()
			if direction.length() <= 0.001:
				return false
			command.set_direction_target_3d(direction.normalized())
			return true
	return false


func can_plan_card(card_data: CardData) -> bool:
	return get_planning_rejection_reason(card_data).is_empty()


func get_planning_rejection_reason(card_data: CardData) -> String:
	if planning_locked or card_data == null:
		return "当前不能规划。"
	if card_data.action_timing == CardData.ActionTiming.QUICK:
		return "速攻牌只能在未来响应窗口使用。"

	var commands := beat_plans[0].get_commands()
	var primary_count := _count_timing(
		commands,
		CardData.ActionTiming.PRIMARY
	)
	if card_data.action_timing == CardData.ActionTiming.PRIMARY:
		if primary_count >= 1:
			return "本行动拍已经包含一张主行动牌。"
	if commands.size() >= ActionBeatPlan.MAX_PLANNED_COMMANDS:
		return "本行动拍已经达到规划上限。"
	if ability_system != null and is_instance_valid(planning_caster):
		return ability_system.get_plan_rejection(planning_caster, card_data, commands)
	return ""


## Adds a command built elsewhere (ability aiming flow, tests). Same rules as
## confirm_targeting.
func add_prepared_command(command: CardCommand) -> bool:
	if command == null or command.card_data == null or planning_locked:
		return false
	if not can_plan_card(command.card_data):
		return false
	command.commit()
	if not beat_plans[0].add_command(command):
		return false
	command_planned.emit(0, command)
	_emit_validity()
	return true


func get_predicted_origin_before_command(
	beat_index: int,
	command_index: int,
	caster: Node3D
) -> Vector3:
	if not is_instance_valid(caster):
		return Vector3.ZERO
	var predicted_origin := caster.global_position
	var last_beat := mini(beat_index, ACTIVE_BEAT_COUNT)
	for index in range(last_beat):
		predicted_origin = _apply_displacements(
			predicted_origin,
			beat_plans[index].get_commands(),
			beat_plans[index].get_command_count(),
			caster
		)
	if beat_index < ACTIVE_BEAT_COUNT:
		predicted_origin = _apply_displacements(
			predicted_origin,
			beat_plans[beat_index].get_commands(),
			command_index,
			caster
		)
	return predicted_origin


func _apply_displacements(
	origin: Vector3,
	commands: Array[CardCommand],
	command_limit: int,
	caster: Node3D
) -> Vector3:
	var predicted_origin := origin
	for index in range(mini(command_limit, commands.size())):
		var command := commands[index]
		if (
			command == null
			or command.card_data == null
			or command.caster != caster
		):
			continue
		if command.extra_data.has("predicted_end"):
			predicted_origin = command.extra_data["predicted_end"]
			continue
		if (
			not command.has_target_position
			or command.spatial_mode != CardCommand.SpatialMode.SPACE_3D
		):
			continue
		if command.card_data.effect_type in [
			CardData.EffectType.MOVE,
			CardData.EffectType.TELEPORT,
		]:
			predicted_origin = command.get_target_position_3d()
	return predicted_origin


func get_predicted_origin_before_beat(
	beat_index: int,
	caster: Node3D
) -> Vector3:
	return get_predicted_origin_before_command(beat_index, 0, caster)


func is_active_plan_valid() -> bool:
	return get_active_plan_invalid_reason().is_empty()


func get_active_plan_invalid_reason() -> String:
	var commands := beat_plans[0].get_commands()
	if commands.is_empty():
		return "请至少规划一张牌。"
	if commands.size() > ActionBeatPlan.MAX_PLANNED_COMMANDS:
		return "本行动拍已经达到规划上限。"
	if _count_timing(commands, CardData.ActionTiming.PRIMARY) > 1:
		return "本行动拍最多包含一张主行动牌。"
	if _count_timing(commands, CardData.ActionTiming.INSTANT) > 2:
		return "本行动拍最多包含两张瞬发牌。"

	for command in commands:
		if command == null or command.card_data == null:
			return "行动计划包含无效Command。"
		if command.card_data.action_timing == CardData.ActionTiming.QUICK:
			return "Quick不能进入规划行动拍。"
	return ""


func _count_timing(
	commands: Array[CardCommand],
	timing: CardData.ActionTiming
) -> int:
	var count := 0
	for command in commands:
		if command != null and command.card_data != null:
			if command.card_data.action_timing == timing:
				count += 1
	return count


func pop_command(beat_index: int) -> CardCommand:
	if planning_locked or beat_index != 0:
		return null
	var command := beat_plans[0].pop_last_command()
	if command == null:
		return null
	command.cancel()
	command_removed.emit(0, command)
	_emit_validity()
	return command


func clear_planning() -> void:
	if not planning_locked:
		_clear_all_plans(true)


func clear_resolved_planning() -> void:
	_clear_all_plans(false)


func _clear_all_plans(cancel_commands: bool) -> void:
	for plan in beat_plans:
		if cancel_commands:
			for command in plan.get_commands():
				command.cancel()
		plan.clear()
	planning_cleared.emit()
	_emit_validity()


func _emit_validity() -> void:
	var reason := get_active_plan_invalid_reason()
	plan_validity_changed.emit(reason.is_empty(), reason)


func get_planned_command_count() -> int:
	return beat_plans[0].get_command_count()


func set_planning_locked(locked: bool) -> void:
	planning_locked = locked


func get_is_planning_locked() -> bool:
	return planning_locked


func get_beat_plan(beat_index: int) -> ActionBeatPlan:
	if beat_index < 0 or beat_index >= beat_plans.size():
		return null
	return beat_plans[beat_index]


func get_beat_commands(beat_index: int) -> Array[CardCommand]:
	var plan := get_beat_plan(beat_index)
	return [] if plan == null else plan.get_commands()

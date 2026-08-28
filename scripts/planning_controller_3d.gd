class_name PlanningController3D
extends Node


signal command_planned(beat_index: int, command: CardCommand)
signal command_removed(beat_index: int, command: CardCommand)
signal planning_cleared
signal internal_order_changed(beat_index: int)

const BEAT_COUNT: int = 2

var beat_plans: Array[ActionBeatPlan] = []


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
	):
		return null

	var aim_state := targeting_controller.get_aim_state()
	if not bool(aim_state.get("active", false)):
		return null

	var beat_index := get_next_available_basic_beat_index()
	if beat_index < 0:
		return null

	var command := CardCommand.create(
		card_data,
		caster,
		beat_index
	)
	if not _apply_target(command, card_data, targeting_controller):
		return null

	command.set_frozen_aim(aim_state.duplicate(true))
	command.commit()

	if not beat_plans[beat_index].add_command(command):
		return null

	command_planned.emit(beat_index, command)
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
			# UNIT锁定不以in_range拒绝；距离只冻结进AimState。
			command.set_unit_target(unit)
			command.spatial_mode = CardCommand.SpatialMode.SPACE_3D
			return true

		CardData.TargetingType.DIRECTION:
			var direction := targeting_controller.direction_3d
			if direction.length() <= 0.001:
				return false
			command.set_direction_target_3d(direction.normalized())
			return true

	return false


func get_next_available_basic_beat_index() -> int:
	for index in range(beat_plans.size()):
		# 当前没有Instant：每个行动拍只允许一张基础牌。
		if beat_plans[index].get_command_count() == 0:
			return index

	return -1


func has_available_basic_beat() -> bool:
	return get_next_available_basic_beat_index() >= 0


func pop_command(beat_index: int) -> CardCommand:
	var plan := get_beat_plan(beat_index)
	if plan == null:
		return null

	var command := plan.pop_last_command()
	if command == null:
		return null

	command.cancel()
	command_removed.emit(beat_index, command)
	return command


func clear_planning() -> void:
	for plan in beat_plans:
		for command in plan.get_commands():
			command.cancel()
		plan.clear()

	planning_cleared.emit()


func rotate_internal_order(beat_index: int) -> void:
	var plan := get_beat_plan(beat_index)
	if plan == null or plan.get_command_count() < 2:
		return

	plan.move_command(plan.get_command_count() - 1, 0)
	internal_order_changed.emit(beat_index)


func get_planned_command_count() -> int:
	var count: int = 0
	for plan in beat_plans:
		count += plan.get_command_count()
	return count


func get_beat_plan(beat_index: int) -> ActionBeatPlan:
	if beat_index < 0 or beat_index >= beat_plans.size():
		return null

	return beat_plans[beat_index]


func get_beat_commands(beat_index: int) -> Array[CardCommand]:
	var plan := get_beat_plan(beat_index)
	if plan == null:
		return []

	return plan.get_commands()

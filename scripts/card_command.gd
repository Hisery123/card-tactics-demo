class_name CardCommand
extends RefCounted


enum CommandState {
	PLANNED,
	COMMITTED,
	RESOLVING,
	RESOLVED,
	CANCELLED,
	SKIPPED
}


enum SpatialMode {
	NONE,
	SPACE_2D,
	SPACE_3D
}


# 原始卡牌数据。
var card_data: CardData

# 谁打出了这张牌。
var caster: Node

# 当前属于第几个行动拍。
var slot_index: int = -1

# 单位锁定牌使用。
var target_unit: Node

# 命令当前使用的世界空间类型。
var spatial_mode: SpatialMode = SpatialMode.NONE

# 地面位置 / 位移终点 / AOE中心等使用。
# Vector2字段保留给现有2D流程直接读取。
var target_position: Vector2 = Vector2.ZERO
var target_position_3d: Vector3 = Vector3.ZERO
var has_target_position: bool = false

# 方向型技能使用。
# Vector2字段保留给现有2D流程直接读取。
var direction: Vector2 = Vector2.RIGHT
var direction_3d: Vector3 = Vector3.FORWARD
var has_direction: bool = false

# 3D规划时冻结的施法意图。执行时必须从caster的真实位置重新应用。
var planned_origin_3d: Vector3 = Vector3.ZERO
var raw_aim_world_position_3d: Vector3 = Vector3.ZERO
var aim_direction_3d: Vector3 = Vector3.ZERO
var aim_requested_distance: float = 0.0
var has_aim_intent_3d: bool = false

# 玩家确认命令那一刻的卡牌仪表盘快照。
# UI进入盖牌槽后直接显示这一份数据，不再跟随鼠标。
var frozen_aim_state: Dictionary = {
	"active": false
}

# 给未来特殊技能、编辑器节点、自定义效果留的扩展数据。
var extra_data: Dictionary = {}

var state: CommandState = CommandState.PLANNED


static func create(
	source_card: CardData,
	source_caster: Node,
	command_slot_index: int
) -> CardCommand:
	var command := CardCommand.new()

	command.card_data = source_card
	command.caster = source_caster
	command.slot_index = command_slot_index
	command.state = CommandState.PLANNED

	return command


func set_unit_target(
	unit: Node
) -> CardCommand:
	target_unit = unit
	return self


func set_position_target(
	position_value: Vector2
) -> CardCommand:
	return set_position_target_2d(position_value)


func set_position_target_2d(
	position_value: Vector2
) -> CardCommand:
	target_position = position_value
	has_target_position = true
	spatial_mode = SpatialMode.SPACE_2D
	return self


func set_position_target_3d(
	position_value: Vector3
) -> CardCommand:
	target_position_3d = position_value
	has_target_position = true
	spatial_mode = SpatialMode.SPACE_3D
	return self


func set_direction_target(
	direction_value: Vector2
) -> CardCommand:
	return set_direction_target_2d(direction_value)


func set_direction_target_2d(
	direction_value: Vector2
) -> CardCommand:
	if direction_value.length() > 0.001:
		direction = direction_value.normalized()
		has_direction = true
		spatial_mode = SpatialMode.SPACE_2D

	return self


func set_direction_target_3d(
	direction_value: Vector3
) -> CardCommand:
	if direction_value.length() > 0.001:
		direction_3d = direction_value.normalized()
		has_direction = true
		spatial_mode = SpatialMode.SPACE_3D

	return self


func set_aim_intent_3d(
	planned_origin: Vector3,
	raw_aim_world_position: Vector3
) -> CardCommand:
	planned_origin_3d = planned_origin
	raw_aim_world_position_3d = raw_aim_world_position
	var flat_offset := Vector3(
		raw_aim_world_position.x - planned_origin.x,
		0.0,
		raw_aim_world_position.z - planned_origin.z
	)
	aim_requested_distance = flat_offset.length()
	aim_direction_3d = (
		Vector3.ZERO
		if aim_requested_distance <= 0.001
		else flat_offset / aim_requested_distance
	)
	has_aim_intent_3d = true
	return self


func get_target_position_2d() -> Vector2:
	return target_position


func get_target_position_3d() -> Vector3:
	return target_position_3d


func get_direction_2d() -> Vector2:
	return direction


func get_direction_3d() -> Vector3:
	return direction_3d


func get_flat_direction_3d() -> Vector3:
	var flat_direction := Vector3(
		direction_3d.x,
		0.0,
		direction_3d.z
	)
	if flat_direction.length() <= 0.001:
		return Vector3.ZERO

	return flat_direction.normalized()


func get_aim_direction_3d() -> Vector3:
	return aim_direction_3d


func set_frozen_aim(
	aim_state: Dictionary
) -> CardCommand:
	frozen_aim_state = aim_state.duplicate(true)
	return self


func commit() -> void:
	state = CommandState.COMMITTED


func begin_resolving() -> void:
	state = CommandState.RESOLVING


func resolve() -> void:
	state = CommandState.RESOLVED


func cancel() -> void:
	state = CommandState.CANCELLED


func skip() -> void:
	state = CommandState.SKIPPED


func get_display_name() -> String:
	if card_data == null:
		return "未知卡牌"

	return card_data.display_name


func get_effect_type() -> int:
	if card_data == null:
		return -1

	return int(card_data.effect_type)


func get_targeting_type() -> int:
	if card_data == null:
		return -1

	return int(card_data.targeting_type)


func is_target_valid() -> bool:
	if target_unit == null:
		return false
	if not is_instance_valid(target_unit):
		return false
	if target_unit.has_method("is_alive"):
		return bool(target_unit.call("is_alive"))
	return true

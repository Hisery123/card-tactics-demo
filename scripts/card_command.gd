class_name CardCommand
extends RefCounted


enum CommandState {
	PLANNED,
	COMMITTED,
	RESOLVING,
	RESOLVED,
	CANCELLED
}


# 原始卡牌数据。
var card_data: CardData

# 谁打出了这张牌。
var caster: Node2D

# 当前属于第几个行动拍。
var slot_index: int = -1

# 单位锁定牌使用。
var target_unit: Node2D

# 地面位置 / 位移终点 / AOE中心等使用。
var target_position: Vector2 = Vector2.ZERO
var has_target_position: bool = false

# 方向型技能使用。
var direction: Vector2 = Vector2.RIGHT
var has_direction: bool = false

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
	source_caster: Node2D,
	command_slot_index: int
) -> CardCommand:
	var command := CardCommand.new()

	command.card_data = source_card
	command.caster = source_caster
	command.slot_index = command_slot_index
	command.state = CommandState.PLANNED

	return command


func set_unit_target(
	unit: Node2D
) -> CardCommand:
	target_unit = unit
	return self


func set_position_target(
	position_value: Vector2
) -> CardCommand:
	target_position = position_value
	has_target_position = true
	return self


func set_direction_target(
	direction_value: Vector2
) -> CardCommand:
	if direction_value.length() > 0.001:
		direction = direction_value.normalized()
		has_direction = true

	return self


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

	return is_instance_valid(target_unit)

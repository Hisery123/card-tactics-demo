class_name ActionBeatPlan
extends RefCounted


const MAX_PLANNED_COMMANDS: int = 2

var beat_index: int = -1
var commands: Array[CardCommand] = []


func _init(index: int = -1) -> void:
	beat_index = index


func add_command(command: CardCommand) -> bool:
	if command == null or commands.size() >= MAX_PLANNED_COMMANDS:
		return false

	# 当前正式规则：同拍最多2张，最多1张PRIMARY；允许2张INSTANT。
	# 两个数组位置只代表真实盖牌/执行顺序。QUICK不进入此数组。
	commands.append(command)
	return true


func remove_command(index: int) -> CardCommand:
	if index < 0 or index >= commands.size():
		return null

	return commands.pop_at(index)


func pop_last_command() -> CardCommand:
	if commands.is_empty():
		return null

	return commands.pop_back()


func clear() -> void:
	commands.clear()


func get_command_count() -> int:
	return commands.size()


func get_commands() -> Array[CardCommand]:
	return commands.duplicate()

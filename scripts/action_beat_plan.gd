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

	# TODO: 同一个行动拍的第二个规划Command未来只用于Instant类型；
	# 当前普通基础牌每拍最多1张。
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


func move_command(from_index: int, to_index: int) -> void:
	if (
		from_index < 0
		or from_index >= commands.size()
		or to_index < 0
		or to_index >= commands.size()
		or from_index == to_index
	):
		return

	var command: CardCommand = commands.pop_at(from_index)
	commands.insert(to_index, command)


func clear() -> void:
	commands.clear()


func get_command_count() -> int:
	return commands.size()


func get_commands() -> Array[CardCommand]:
	return commands.duplicate()

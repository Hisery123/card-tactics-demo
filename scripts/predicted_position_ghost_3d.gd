class_name PredictedPositionGhost3D
extends Node3D


@onready var order_label: Label3D = $OrderLabel3D


func set_command_order(command_index: int) -> void:
	order_label.text = "①" if command_index == 0 else "②"


func show_at(world_position: Vector3, command_index: int) -> void:
	global_position = world_position
	set_command_order(command_index)
	visible = true


func hide_ghost() -> void:
	visible = false

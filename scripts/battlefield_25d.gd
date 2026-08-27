class_name Battlefield25D
extends Node3D


@onready var player: CharacterBody3D = $Player3D
@onready var targeting_controller: Node3D = $TargetingController3D


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_RIGHT
		and event.pressed
	):
		var ground_position: Variant = targeting_controller.call(
			&"get_ground_position",
			event.position
		)
		if ground_position is Vector3:
			player.call(&"move_to", ground_position)

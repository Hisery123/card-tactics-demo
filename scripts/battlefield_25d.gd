class_name Battlefield25D
extends Node3D


@export var debug_direct_movement: bool = false

@onready var player: CharacterBody3D = $Player3D
@onready var targeting_controller: TargetingController3D = $TargetingController3D


func _unhandled_input(event: InputEvent) -> void:
	if not debug_direct_movement:
		return

	if (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_RIGHT
		and event.pressed
	):
		if targeting_controller.is_targeting():
			return

		var ground_position: Variant = targeting_controller.call(
			&"get_ground_position",
			event.position
		)
		if ground_position is Vector3:
			player.call(&"move_to_world_position", ground_position)

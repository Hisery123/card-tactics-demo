extends Node3D

## Visual facing only. Physics, movement and combat remain on the parent.
## Source model is assumed to face +Z; adjust this if manual inspection differs.
@export var model_forward_yaw_offset_degrees: float = 180.0

func _process(_delta: float) -> void:
	var actor := get_parent() as CharacterBody3D
	if actor == null:
		return
	var direction := Vector3(actor.velocity.x, 0.0, actor.velocity.z)
	if direction.length_squared() > 0.0001:
		rotation.y = atan2(-direction.x, -direction.z) + deg_to_rad(model_forward_yaw_offset_degrees)

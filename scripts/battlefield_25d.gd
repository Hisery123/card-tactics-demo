class_name Battlefield25D
extends Node3D


@export var ray_length: float = 1000.0
@export_flags_3d_physics var ground_collision_mask: int = 1

@onready var camera: Camera3D = $CameraRig/Camera3D
@onready var target_marker: Node3D = $TargetMarker3D


func _ready() -> void:
	target_marker.visible = false


func _process(_delta: float) -> void:
	_update_target_marker()


func _update_target_marker() -> void:
	var mouse_position: Vector2 = get_viewport().get_mouse_position()
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_position)
	var ray_end: Vector3 = (
		ray_origin
		+ camera.project_ray_normal(mouse_position) * ray_length
	)
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		ground_collision_mask
	)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)

	if hit.is_empty():
		target_marker.visible = false
		return

	target_marker.global_position = hit["position"] + Vector3.UP * 0.04
	target_marker.visible = true

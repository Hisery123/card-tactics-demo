class_name Player25D
extends CharacterBody3D


signal action_finished

@export var move_speed: float = 5.0
@export var stopping_distance: float = 0.1

var target_position: Vector3 = Vector3.ZERO
var is_moving: bool = false

var _gravity: float = float(
	ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
)


func move_to(world_position: Vector3) -> void:
	target_position = Vector3(
		world_position.x,
		global_position.y,
		world_position.z
	)
	is_moving = true


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if is_moving:
		_update_horizontal_velocity(delta)
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()

	if is_moving and _horizontal_distance_to_target() <= stopping_distance:
		_finish_movement()


func _update_horizontal_velocity(delta: float) -> void:
	var offset := Vector3(
		target_position.x - global_position.x,
		0.0,
		target_position.z - global_position.z
	)
	var distance := offset.length()

	if distance <= stopping_distance:
		_finish_movement()
		return

	var safe_delta := maxf(delta, 0.000001)
	var maximum_speed_without_overshoot := (
		(distance - stopping_distance) / safe_delta
	)
	var current_speed := minf(
		move_speed,
		maximum_speed_without_overshoot
	)
	var direction := offset / distance
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed


func _horizontal_distance_to_target() -> float:
	var current_xz := Vector2(global_position.x, global_position.z)
	var target_xz := Vector2(target_position.x, target_position.z)
	return current_xz.distance_to(target_xz)


func _finish_movement() -> void:
	if not is_moving:
		return

	velocity.x = 0.0
	velocity.z = 0.0
	is_moving = false
	action_finished.emit()

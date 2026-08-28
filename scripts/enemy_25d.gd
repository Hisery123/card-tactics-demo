class_name Enemy25D
extends CharacterBody3D


signal health_changed(current: int, maximum: int)
signal died
signal action_finished

@export var max_health: int = 20
@export var move_speed: float = 5.0
@export var stopping_distance: float = 0.1
var current_health: int = 20
var target_position: Vector3 = Vector3.ZERO
var is_moving: bool = false
var movement_generation: int = 0

var _gravity: float = float(
	ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
)


func _ready() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


func execute_move_effect(world_position: Vector3) -> bool:
	movement_generation += 1
	var my_generation := movement_generation
	target_position = Vector3(
		world_position.x,
		global_position.y,
		world_position.z
	)
	var distance := _horizontal_distance_to_target()
	if distance <= stopping_distance:
		_snap_to_target_xz()
		is_moving = false
		velocity.x = 0.0
		velocity.z = 0.0
		await get_tree().physics_frame
		return my_generation == movement_generation

	is_moving = true
	while is_moving and my_generation == movement_generation:
		await get_tree().physics_frame
	return my_generation == movement_generation and not is_moving


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	else:
		velocity.y = 0.0

	if is_moving:
		var offset := Vector3(
			target_position.x - global_position.x,
			0.0,
			target_position.z - global_position.z
		)
		var distance := offset.length()
		if distance <= stopping_distance:
			_snap_to_target_xz()
			_finish_movement()
		else:
			var safe_delta := maxf(delta, 0.000001)
			var current_speed := minf(move_speed, distance / safe_delta)
			var direction := offset / distance
			velocity.x = direction.x * current_speed
			velocity.z = direction.z * current_speed
	else:
		velocity.x = 0.0
		velocity.z = 0.0

	move_and_slide()
	if is_moving and _horizontal_distance_to_target() <= stopping_distance:
		_snap_to_target_xz()
		_finish_movement()


func _horizontal_distance_to_target() -> float:
	return Vector2(global_position.x, global_position.z).distance_to(
		Vector2(target_position.x, target_position.z)
	)


func _snap_to_target_xz() -> void:
	global_position = Vector3(
		target_position.x,
		global_position.y,
		target_position.z
	)


func _finish_movement() -> void:
	if not is_moving:
		return
	is_moving = false
	velocity.x = 0.0
	velocity.z = 0.0
	action_finished.emit()


func take_damage(amount: int) -> void:
	if amount <= 0 or is_defeated():
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, max_health)
	if is_defeated():
		is_moving = false
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		visible = false
		died.emit()


func get_current_health() -> int:
	return current_health


func is_defeated() -> bool:
	return current_health <= 0

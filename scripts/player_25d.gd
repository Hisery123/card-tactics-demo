class_name Player25D
extends CharacterBody3D

const COMBATANT_TEAMS = preload("res://scripts/combatant_teams_3d.gd")


signal action_finished
signal health_changed(current: int, maximum: int)
signal died

@export var move_speed: float = 5.0
@export var stopping_distance: float = 0.1
@export var max_health: int = 20
@export var team_id: int = COMBATANT_TEAMS.PLAYER
@export var combatant_label: String = "Hero"
## HUD portrait or emblem. Presentation only.
@export var portrait: Texture2D

var target_position: Vector3 = Vector3.ZERO
var is_moving: bool = false
var movement_generation: int = 0
var current_health: int = 20
var skip_next_command_count: int = 0
var current_move_speed_multiplier: float = 1.0
var movement_time_budget: float = 0.0
var elapsed_move_time: float = 0.0

var _gravity: float = float(
	ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
)


func _ready() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


func move_to_world_position(world_position: Vector3) -> bool:
	movement_generation += 1
	var next_target := Vector3(
		world_position.x,
		global_position.y,
		world_position.z
	)
	var current_xz := Vector2(global_position.x, global_position.z)
	var next_xz := Vector2(next_target.x, next_target.z)
	var planned_distance := current_xz.distance_to(next_xz)
	movement_time_budget = planned_distance / maxf(move_speed, 0.001)
	elapsed_move_time = 0.0
	target_position = next_target
	if planned_distance <= stopping_distance:
		_snap_to_target_xz()
		velocity.x = 0.0
		velocity.z = 0.0
		is_moving = false
		return false

	is_moving = true
	return true


func move_to(world_position: Vector3) -> void:
	move_to_world_position(world_position)


func teleport_to_world_position(world_position: Vector3) -> void:
	movement_generation += 1
	is_moving = false
	velocity.x = 0.0
	velocity.z = 0.0
	movement_time_budget = 0.0
	elapsed_move_time = 0.0
	global_position = Vector3(
		world_position.x,
		global_position.y,
		world_position.z
	)


func add_skip_next_command(count: int = 1) -> void:
	skip_next_command_count += maxi(count, 0)


func consume_skip_next_command() -> bool:
	if skip_next_command_count <= 0:
		return false
	skip_next_command_count -= 1
	return true


func apply_beat_move_speed_multiplier(multiplier: float) -> void:
	current_move_speed_multiplier = minf(
		current_move_speed_multiplier,
		clampf(multiplier, 0.01, 1.0)
	)


func clear_beat_temporary_effects() -> void:
	current_move_speed_multiplier = 1.0


func execute_move_effect(world_position: Vector3) -> bool:
	var started := move_to_world_position(world_position)
	var my_generation := movement_generation
	var distance := _horizontal_distance_to_target()
	print("MOVE START generation=%d distance=%.3f" % [
		my_generation,
		distance
	])

	if not started:
		await get_tree().physics_frame
		print("MOVE COMPLETE generation=%d position=%s" % [
			my_generation,
			str(global_position)
		])
		return my_generation == movement_generation

	while is_moving and my_generation == movement_generation:
		await get_tree().physics_frame

	return my_generation == movement_generation and not is_moving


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

	if is_moving:
		elapsed_move_time += delta
		if _horizontal_distance_to_target() <= stopping_distance:
			_snap_to_target_xz()
			_finish_movement()
		elif elapsed_move_time >= movement_time_budget:
			# Slow可能让时间预算先耗尽；停在当前真实位置并正常完成。
			_finish_movement()


func _update_horizontal_velocity(delta: float) -> void:
	var offset := Vector3(
		target_position.x - global_position.x,
		0.0,
		target_position.z - global_position.z
	)
	var distance := offset.length()

	if distance <= stopping_distance:
		_snap_to_target_xz()
		_finish_movement()
		return

	var safe_delta := maxf(delta, 0.000001)
	var actual_speed := move_speed * current_move_speed_multiplier
	var current_speed := minf(
		actual_speed,
		distance / safe_delta
	)
	var direction := offset / distance
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed


func _horizontal_distance_to_target() -> float:
	var current_xz := Vector2(global_position.x, global_position.z)
	var target_xz := Vector2(target_position.x, target_position.z)
	return current_xz.distance_to(target_xz)


func _snap_to_target_xz() -> void:
	global_position = Vector3(
		target_position.x,
		global_position.y,
		target_position.z
	)


func _finish_movement() -> void:
	if not is_moving:
		return

	velocity.x = 0.0
	velocity.z = 0.0
	is_moving = false
	print("MOVE COMPLETE generation=%d position=%s" % [
		movement_generation,
		str(global_position)
	])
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


func get_current_hp() -> int:
	return current_health


func get_team_id() -> int:
	return team_id


func is_alive() -> bool:
	return not is_defeated()


func is_defeated() -> bool:
	return current_health <= 0

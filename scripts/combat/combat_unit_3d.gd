class_name CombatUnit3D
extends CharacterBody3D
## Shared body of every battlefield combatant (heroes, enemies, summons).
##
## Owns only physical state: health, movement and the per-beat movement
## modifiers. Class rules, resources and statuses live in AbilitySystem.

signal action_finished
signal health_changed(current: int, maximum: int)
signal died

@export var move_speed: float = 5.0
@export var stopping_distance: float = 0.1
@export var max_health: int = 20
@export var team_id: int = 0
@export var combatant_label: String = "Unit"
## HUD portrait or emblem. Presentation only.
@export var portrait: Texture2D
## Optional class / enemy definition. Applied before the first frame.
@export var definition: CombatantDefinition
## Replaces the definition's name (two heroes of one class, numbered wolves).
@export var label_override: String = ""

var target_position: Vector3 = Vector3.ZERO
var is_moving: bool = false
var movement_generation: int = 0
var current_health: int = 20
var skip_next_command_count: int = 0
## Strongest slow of this beat (1.0 = none). Slows never stack.
var current_move_speed_multiplier: float = 1.0
## Haste from auras. Combined with the strongest slow, never raises the
## distance a move card may cover.
var move_speed_bonus_multiplier: float = 1.0
## Rooted units finish the beat where they stand.
var beat_movement_locked: bool = false
var movement_time_budget: float = 0.0
var elapsed_move_time: float = 0.0
var _active_move_speed: float = 5.0

var _gravity: float = float(
	ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)
)


func _ready() -> void:
	if definition != null:
		apply_definition(definition)
	current_health = max_health
	health_changed.emit(current_health, max_health)


func apply_definition(value: CombatantDefinition) -> void:
	definition = value
	if value == null:
		return
	max_health = value.max_health
	move_speed = CardSpatial3D.card_speed_to_world(value.move_speed)
	combatant_label = value.display_name if label_override.is_empty() else label_override
	if value.portrait != null:
		portrait = value.portrait
	current_health = max_health


func move_to_world_position(world_position: Vector3, speed_override: float = -1.0) -> bool:
	movement_generation += 1
	_active_move_speed = speed_override if speed_override > 0.0 else move_speed
	var next_target := Vector3(world_position.x, global_position.y, world_position.z)
	var planned_distance := Vector2(global_position.x, global_position.z).distance_to(
		Vector2(next_target.x, next_target.z)
	)
	movement_time_budget = planned_distance / maxf(_active_move_speed, 0.001)
	elapsed_move_time = 0.0
	target_position = next_target
	if beat_movement_locked:
		target_position = global_position
		is_moving = false
		return false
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


func execute_move_effect(world_position: Vector3, speed_override: float = -1.0) -> bool:
	var started := move_to_world_position(world_position, speed_override)
	var my_generation := movement_generation
	if not started:
		await get_tree().physics_frame
		return my_generation == movement_generation
	while is_moving and my_generation == movement_generation:
		await get_tree().physics_frame
	return my_generation == movement_generation and not is_moving


func teleport_to_world_position(world_position: Vector3) -> void:
	movement_generation += 1
	is_moving = false
	velocity.x = 0.0
	velocity.z = 0.0
	movement_time_budget = 0.0
	elapsed_move_time = 0.0
	global_position = Vector3(world_position.x, global_position.y, world_position.z)


## Ends the current movement where the unit stands (dash hit, root, pull).
func stop_movement() -> void:
	if is_moving:
		target_position = global_position
		_finish_movement()


## Rooted for the rest of the beat: current and later moves do not advance.
func lock_beat_movement() -> void:
	beat_movement_locked = true
	stop_movement()


## Shortens the movement in progress by a world distance (never reverses).
func reduce_remaining_move(world_distance: float) -> void:
	if not is_moving or world_distance <= 0.0:
		return
	var remaining := _horizontal_distance_to_target()
	var kept := maxf(remaining - world_distance, 0.0)
	if kept <= stopping_distance:
		stop_movement()
		return
	var direction := (target_position - global_position)
	direction.y = 0.0
	target_position = global_position + direction.normalized() * kept
	target_position.y = global_position.y


func get_remaining_move_distance() -> float:
	return _horizontal_distance_to_target() if is_moving else 0.0


func get_move_direction() -> Vector3:
	if not is_moving:
		return Vector3.ZERO
	var direction := target_position - global_position
	direction.y = 0.0
	return direction.normalized() if direction.length() > 0.001 else Vector3.ZERO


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
	beat_movement_locked = false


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
	var actual_speed := (
		_active_move_speed
		* current_move_speed_multiplier
		* move_speed_bonus_multiplier
	)
	var current_speed := minf(actual_speed, distance / maxf(delta, 0.000001))
	var direction := offset / distance
	velocity.x = direction.x * current_speed
	velocity.z = direction.z * current_speed


func _horizontal_distance_to_target() -> float:
	return Vector2(global_position.x, global_position.z).distance_to(
		Vector2(target_position.x, target_position.z)
	)


func _snap_to_target_xz() -> void:
	global_position = Vector3(target_position.x, global_position.y, target_position.z)


func _finish_movement() -> void:
	if not is_moving:
		return
	velocity.x = 0.0
	velocity.z = 0.0
	is_moving = false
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


func heal(amount: int) -> void:
	if amount <= 0 or is_defeated() or current_health >= max_health:
		return
	current_health = mini(current_health + amount, max_health)
	health_changed.emit(current_health, max_health)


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

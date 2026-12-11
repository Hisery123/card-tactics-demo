class_name PartyAvatar3D
extends CharacterBody3D

signal movement_finished

@export var move_speed: float = 6.0
@export var stopping_distance: float = 0.08
@export var interaction_distance: float = 1.8

var target_position: Vector3
var is_moving: bool = false
var pending_interactable: Interactable3D
var exploration_enabled: bool = true
var saved_collision_layer: int
var saved_collision_mask: int
# Straight-line movement has no path finding: give up when an obstacle holds
# the party in place, instead of running on the spot forever.
var _stuck_time: float = 0.0
var _last_position: Vector3
var _step_distance: float = 0.0


func _ready() -> void:
	saved_collision_layer = collision_layer
	saved_collision_mask = collision_mask


func move_to(world_position: Vector3, interact_after_arrival: Interactable3D = null) -> void:
	if not exploration_enabled:
		return
	target_position = Vector3(world_position.x, global_position.y, world_position.z)
	pending_interactable = interact_after_arrival
	is_moving = true
	_stuck_time = 0.0
	_last_position = global_position


func stop_movement() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	pending_interactable = null


func set_exploration_enabled(enabled: bool) -> void:
	exploration_enabled = enabled
	stop_movement()
	visible = enabled
	set_physics_process(enabled)
	collision_layer = saved_collision_layer if enabled else 0
	collision_mask = saved_collision_mask if enabled else 0


func _physics_process(delta: float) -> void:
	if not is_moving:
		velocity = Vector3.ZERO
		return
	var offset := target_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	var arrival_distance := interaction_distance if pending_interactable != null else stopping_distance
	if distance <= arrival_distance:
		_finish_movement()
		return
	var safe_delta := maxf(delta, 0.0001)
	var speed := minf(move_speed, maxf(distance - arrival_distance, 0.0) / safe_delta)
	velocity = offset.normalized() * speed
	move_and_slide()
	var moved := global_position.distance_to(_last_position)
	_last_position = global_position
	_step_distance += moved
	if _step_distance > 1.9:
		_step_distance = 0.0
		AudioManager.play_sfx(&"footstep", -6.0, 0.15)
	_stuck_time = _stuck_time + delta if moved < speed * delta * 0.15 else 0.0
	if _stuck_time > 0.45:
		_finish_movement()
		return
	if global_position.distance_to(target_position) <= arrival_distance:
		_finish_movement()


func _finish_movement() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	var interactable := pending_interactable
	pending_interactable = null
	movement_finished.emit()
	if is_instance_valid(interactable) and interactable.is_available():
		if global_position.distance_to(interactable.global_position) > interaction_distance + 2.5:
			return          # blocked on the way; do not interact from afar
		AudioManager.play_sfx(interactable.interact_sfx)
		interactable.interact(self)

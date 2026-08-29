class_name PartyAvatar3D
extends CharacterBody3D

signal movement_finished

@export var move_speed: float = 6.0
@export var stopping_distance: float = 0.08
@export var interaction_distance: float = 1.8

var target_position: Vector3
var is_moving: bool = false
var pending_interactable: Interactable3D


func move_to(world_position: Vector3, interact_after_arrival: Interactable3D = null) -> void:
	target_position = Vector3(world_position.x, global_position.y, world_position.z)
	pending_interactable = interact_after_arrival
	is_moving = true


func stop_movement() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	pending_interactable = null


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
	if global_position.distance_to(target_position) <= arrival_distance:
		_finish_movement()


func _finish_movement() -> void:
	is_moving = false
	velocity = Vector3.ZERO
	var interactable := pending_interactable
	pending_interactable = null
	movement_finished.emit()
	if is_instance_valid(interactable) and interactable.is_available():
		interactable.interact(self)

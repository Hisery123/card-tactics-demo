class_name Projectile3D
extends Area3D


signal hit(target: Node)
signal finished

@export var damage: int = 0
@export var speed: float = 14.0
@export var max_distance: float = 18.0
@export var width: float = 0.28

var direction: Vector3 = Vector3.FORWARD
var source: Node3D
var source_team_id: int = -1
var start_position: Vector3 = Vector3.ZERO
var has_launched: bool = false
var has_finished: bool = false

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_width()


func launch(origin: Vector3, launch_direction: Vector3) -> void:
	global_position = origin
	var flat_direction := Vector3(
		launch_direction.x,
		0.0,
		launch_direction.z
	)
	direction = (
		flat_direction.normalized()
		if flat_direction.length() > 0.001
		else Vector3.FORWARD
	)
	start_position = global_position
	has_launched = true


func _physics_process(delta: float) -> void:
	if not has_launched or has_finished:
		return
	global_position += direction * speed * delta
	if global_position.distance_to(start_position) >= max_distance:
		_finish()


func _on_body_entered(body: Node3D) -> void:
	if has_finished or body == source:
		return
	if not body.has_method("get_team_id"):
		return
	if int(body.call("get_team_id")) == source_team_id:
		return
	if body.has_method("is_alive") and not bool(body.call("is_alive")):
		return
	hit.emit(body)
	_finish()


func _update_width() -> void:
	if collision_shape != null and collision_shape.shape is SphereShape3D:
		collision_shape.shape.radius = maxf(width * 0.5, 0.02)
	if visual != null and visual.mesh is SphereMesh:
		visual.mesh.radius = maxf(width * 0.5, 0.02)
		visual.mesh.height = maxf(width, 0.04)


func _finish() -> void:
	if has_finished:
		return
	has_finished = true
	finished.emit()
	queue_free()

class_name Projectile3D
extends Area3D

const VFX_LIBRARY = preload("res://resources/vfx/library.tres")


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
var presentation_style: StringName = &"magic_bolt"
var presentation: Node3D
## Piercing shots keep flying and report every body once.
var pierce: bool = false
## World distance after which the shot becomes piercing (-1 = never).
var pierce_after_distance: float = -1.0
var hit_bodies: Array[Node] = []

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_update_width()
	visual.visible = false
	var visual_scene: PackedScene = VFX_LIBRARY.projectiles.get(presentation_style)
	if visual_scene == null:
		push_warning("Unknown projectile VFX: %s; using magic_bolt" % presentation_style)
		visual_scene = VFX_LIBRARY.projectiles.get(&"magic_bolt")
	if visual_scene != null:
		var instance := visual_scene.instantiate()
		if instance is Node3D:
			presentation = instance as Node3D
			add_child(presentation)
		else:
			instance.free()
			push_warning("Projectile visual scene must have a Node3D root")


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
	if presentation != null:
		presentation.look_at(global_position + direction, Vector3.UP)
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
	if hit_bodies.has(body):
		return
	hit_bodies.append(body)
	var keeps_flying := pierce or (
		pierce_after_distance >= 0.0
		and get_travelled_distance() >= pierce_after_distance
	)
	hit.emit(body)
	if not keeps_flying:
		_finish()


func get_travelled_distance() -> float:
	return global_position.distance_to(start_position)


func _update_width() -> void:
	if collision_shape != null and collision_shape.shape is SphereShape3D:
		# Each projectile owns its configured shape; shared resources must not let
		# simultaneous cards with different widths change one another's collision.
		collision_shape.shape = collision_shape.shape.duplicate()
		collision_shape.shape.radius = maxf(width * 0.5, 0.02)


func _finish() -> void:
	if has_finished:
		return
	has_finished = true
	finished.emit()
	queue_free()

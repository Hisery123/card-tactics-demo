class_name PlaceholderCreatureVisual3D
extends CharacterVisual3D
## Primitive-built stand-in for creatures without a model yet (wolf, treant).
## Implements the CharacterVisual3D surface with tweens so the animation
## director, facing and death handling work unchanged.

enum Creature { WOLF, TREANT }

@export var creature: Creature = Creature.WOLF
@export var body_color: Color = Color(0.55, 0.52, 0.47)
@export var accent_color: Color = Color(0.3, 0.28, 0.26)
@export var size: float = 1.0

var _body: Node3D
var _tween: Tween
var _time: float = 0.0


func _ready() -> void:
	_body = Node3D.new()
	add_child(_body)
	# The unit origin sits at capsule centre; drop the model to the ground.
	_body.position.y = -1.1
	_body.scale = Vector3.ONE * size
	if creature == Creature.WOLF:
		_build_wolf()
	else:
		_build_treant()


func _physics_process(delta: float) -> void:
	_time += delta
	if _dead:
		return
	var actor := get_parent() as CharacterBody3D
	var moving := actor != null and Vector2(actor.velocity.x, actor.velocity.z).length() > 0.2
	if moving:
		face_direction(Vector3(actor.velocity.x, 0.0, actor.velocity.z), false)
	var bob_speed := 14.0 if moving else 2.4
	var bob_height := 0.07 if moving else 0.025
	_body.position.y = -1.1 + absf(sin(_time * bob_speed)) * bob_height * size


func has_state(_state: StringName) -> bool:
	return true


func play_idle() -> bool:
	return true


func play_walk() -> bool:
	return true


func play_run() -> bool:
	return true


func play_attack() -> bool:
	_punch(Vector3(0.0, 0.0, -0.45), 0.09)
	return true


func play_cast() -> bool:
	_punch(Vector3(0.0, 0.25, 0.0), 0.12)
	return true


func play_hit() -> bool:
	_punch(Vector3(0.0, 0.0, 0.2), 0.05)
	return true


func play_death() -> bool:
	if _dead:
		return false
	_dead = true
	_kill_tween()
	_tween = create_tween().set_parallel(true)
	_tween.tween_property(_body, "rotation:z", deg_to_rad(88.0), 0.45).set_ease(Tween.EASE_IN)
	_tween.tween_property(_body, "scale", _body.scale * Vector3(1.0, 0.75, 1.0), 0.45)
	return true


func reset_state() -> void:
	_dead = false
	_kill_tween()
	_body.rotation = Vector3.ZERO
	_body.scale = Vector3.ONE * size


func face_direction(direction: Vector3, _instant: bool = true) -> void:
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length() > 0.001:
		rotation.y = atan2(-flat.x, -flat.z)


func _punch(local_offset: Vector3, time: float) -> void:
	if _dead:
		return
	_kill_tween()
	_tween = create_tween()
	_tween.tween_property(_body, "position", Vector3(0.0, -1.1, 0.0) + local_offset * size, time)
	_tween.tween_property(_body, "position", Vector3(0.0, -1.1, 0.0), time * 2.0)


func _kill_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()


func _build_wolf() -> void:
	_box(Vector3(0.0, 0.62, 0.05), Vector3(0.42, 0.42, 1.15), body_color)
	_box(Vector3(0.0, 0.78, -0.62), Vector3(0.36, 0.36, 0.42), body_color)
	_box(Vector3(0.0, 0.7, -0.92), Vector3(0.2, 0.18, 0.3), accent_color)
	for x: float in [-0.13, 0.13]:
		_box(Vector3(x, 1.02, -0.58), Vector3(0.09, 0.2, 0.08), accent_color)
		for z: float in [-0.38, 0.45]:
			_box(Vector3(x * 1.3, 0.22, z), Vector3(0.12, 0.45, 0.12), accent_color)
	var tail := _box(Vector3(0.0, 0.75, 0.75), Vector3(0.12, 0.12, 0.5), accent_color)
	tail.rotation.x = deg_to_rad(28.0)


func _build_treant() -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.3
	trunk_mesh.bottom_radius = 0.48
	trunk_mesh.height = 1.7
	trunk_mesh.radial_segments = 8
	trunk.mesh = trunk_mesh
	trunk.position.y = 0.85
	trunk.material_override = _material(accent_color)
	_body.add_child(trunk)
	for offset: Vector3 in [Vector3(0.0, 2.05, 0.0), Vector3(0.45, 1.75, 0.1), Vector3(-0.42, 1.8, -0.12)]:
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 0.55
		crown_mesh.height = 0.95
		crown_mesh.radial_segments = 8
		crown_mesh.rings = 4
		crown.mesh = crown_mesh
		crown.position = offset
		crown.material_override = _material(body_color)
		_body.add_child(crown)
	for x: float in [-0.55, 0.55]:
		var arm := _box(Vector3(x, 1.15, -0.2), Vector3(0.16, 0.16, 0.75), accent_color)
		arm.rotation.y = deg_to_rad(18.0 if x > 0.0 else -18.0)
	for x: float in [-0.12, 0.12]:
		_box(Vector3(x, 1.25, -0.33), Vector3(0.08, 0.08, 0.05), Color(1.0, 0.85, 0.3))


func _box(at: Vector3, box_size: Vector3, color: Color) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box_size
	instance.mesh = mesh
	instance.position = at
	instance.material_override = _material(color)
	_body.add_child(instance)
	return instance


func _material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.roughness = 0.9
	return result

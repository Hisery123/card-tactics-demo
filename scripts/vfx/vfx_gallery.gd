extends Node3D

## Isolated visual authoring sandbox. No battle commands or damage simulation.
var manager: BattleVFXManager

func _ready() -> void:
	var camera := Camera3D.new()
	add_child(camera)
	camera.position = Vector3(9, 14, 17)
	camera.look_at(Vector3(0, 0, 0))
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 17
	camera.current = true
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(24, 18)
	floor_mesh.mesh = plane
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(0.065, 0.09, 0.12)
	floor_mesh.material_override = material
	add_child(floor_mesh)
	manager = preload("res://scripts/vfx/vfx_manager.gd").new()
	manager.resolver_path = NodePath("MissingResolver")
	add_child(manager)
	for index in manager.library.effects.size():
		var label := Label3D.new()
		label.text = str(manager.library.effects[index].id)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.font_size = 32
		label.pixel_size = 0.008
		add_child(label)
		label.position = _slot(index) + Vector3(0, 1.25, 0)
	var timer := Timer.new()
	timer.wait_time = 1.6
	timer.timeout.connect(_replay)
	add_child(timer)
	timer.start()
	_replay()

func _slot(index: int) -> Vector3:
	return Vector3(float(index % 4) * 3.3 - 5.0, 0.07, float(index / 4) * 3.0 - 3.0)

func _replay() -> void:
	for index in manager.library.effects.size():
		manager.spawn(manager.library.effects[index].id, _slot(index))
	for index in 2:
		var id: StringName = &"arrow" if index == 0 else &"magic_bolt"
		var projectile := manager.library.projectiles[id].instantiate() as Node3D
		add_child(projectile)
		projectile.position = Vector3(-6, 0.7, 6.0 + float(index))
		projectile.look_at(projectile.global_position + Vector3.RIGHT)
		var tween := projectile.create_tween()
		tween.tween_property(projectile, "position:x", 6.0, 1.0)
		tween.tween_callback(projectile.queue_free)

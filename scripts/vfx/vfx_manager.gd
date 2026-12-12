class_name BattleVFXManager
extends Node3D

const INSTANCE = preload("res://scenes/vfx/vfx_instance.tscn")
@export var library: VFXLibrary = preload("res://resources/vfx/library.tres")
@export var resolver_path: NodePath = NodePath("../CardEffectResolver3D")
@export_range(8, 256) var max_instances: int = 64
@export var enabled: bool = true

func _ready() -> void:
	var resolver := get_node_or_null(resolver_path)
	if resolver != null:
		resolver.presentation_requested.connect(_on_presentation)
	for unit in get_parent().get_children():
		register_unit(unit)


## Also called for units that join mid-battle (summons).
func register_unit(unit: Node) -> void:
	if unit.has_signal("health_changed") and not unit.has_meta(&"vfx_registered"):
		unit.set_meta(&"vfx_registered", true)
		unit.health_changed.connect(_on_health_changed.bind(unit, [int(unit.get("current_health"))]))

func spawn(id: StringName, world_position: Vector3) -> Node3D:
	if not enabled or id.is_empty() or get_child_count() >= max_instances:
		return null
	var data := library.find(id)
	if data == null:
		push_warning("Unknown VFX: %s" % id)
		return null
	var instance := (data.scene if data.scene != null else INSTANCE).instantiate()
	if not instance is Node3D or not instance.has_method("play"):
		instance.free()
		push_warning("VFX scene must be Node3D with play(definition): %s" % id)
		return null
	var effect := instance as Node3D
	add_child(effect)
	effect.global_position = world_position
	effect.call("play", data)
	# Authored replacements also have a bounded lifetime.
	var cleanup := effect.create_tween()
	cleanup.tween_interval(data.duration + 0.1)
	cleanup.tween_callback(effect.queue_free)
	return effect

func ground_position(origin: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(origin + Vector3.UP * 5, origin + Vector3.DOWN * 50, 1)
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	return (result.get("position", origin) as Vector3) + Vector3.UP * 0.06

func _on_presentation(stage: StringName, command: CardCommand, target: Node3D, origin: Vector3) -> void:
	var card := command.card_data
	match stage:
		&"attack":
			var slash := spawn(card.cast_vfx, origin.lerp(target.global_position, 0.45))
			if slash != null:
				var direction := target.global_position - origin
				slash.rotation.y = atan2(direction.x, direction.z)
		&"cast":
			spawn(card.cast_vfx, origin)
			spawn(card.ground_vfx, ground_position(origin))
		&"impact", &"projectile_contact":
			var camera := get_viewport().get_camera_3d()
			var visual_origin := origin
			if camera != null:
				visual_origin += (camera.global_position - origin).normalized() * 0.7
			spawn(card.impact_vfx, visual_origin)
			spawn(&"impact_ring", ground_position(origin))
			if stage == &"impact":
				_impact_feedback(card, target, origin)
		&"impact_feedback":
			_impact_feedback(card, target, origin)
		&"blink_out":
			spawn(card.cast_vfx, ground_position(origin))
		&"blink_in":
			spawn(card.impact_vfx, ground_position(origin))

func _impact_feedback(card: CardData, target: Node3D, origin: Vector3) -> void:
	if not card.buff_vfx.is_empty():
		spawn(card.buff_vfx, ground_position(origin))
	_flash(target)

func _flash(target: Node3D) -> void:
	if not enabled or not is_instance_valid(target):
		return
	var model := target.get_node_or_null("VisualRoot")
	if model == null:
		model = target.get_node_or_null("BardVisual3D")
	var meshes: Array[Node] = []
	if model != null:
		meshes = model.find_children("*", "MeshInstance3D", true, false)
	else:
		model = target.get_node_or_null("MeshInstance3D")
		if model != null:
			meshes.append(model)
	if model != null and not model.has_meta("vfx_recoil"):
		var original_scale: Vector3 = model.scale
		model.set_meta("vfx_recoil", true)
		var recoil := model.create_tween()
		recoil.tween_property(model, "scale", original_scale * Vector3(1.035, 0.97, 1.035), 0.035)
		recoil.tween_property(model, "scale", original_scale, 0.12)
		recoil.tween_callback(func() -> void: model.remove_meta("vfx_recoil"))
	for node in meshes:
		var mesh := node as MeshInstance3D
		if mesh.get_parent() == target and mesh.name != "MeshInstance3D":
			continue
		# Do not touch selection rings, health bars, or imported base materials.
		if mesh.mesh == null or mesh.is_in_group("vfx_no_flash"):
			continue
		if mesh.has_meta("vfx_flash"):
			continue
		var previous := mesh.material_overlay
		var overlay := StandardMaterial3D.new()
		overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		overlay.albedo_color = Color(1, 0.95, 0.8, 0.65)
		mesh.material_overlay = overlay
		mesh.set_meta("vfx_flash", true)
		var tween := mesh.create_tween()
		tween.tween_property(overlay, "albedo_color:a", 0.0, 0.14)
		tween.tween_callback(func() -> void:
			mesh.material_overlay = previous
			mesh.remove_meta("vfx_flash"))

func _on_health_changed(current: int, _maximum: int, unit: Node3D, previous: Array) -> void:
	var difference := current - int(previous[0])
	previous[0] = current
	if not enabled or difference == 0 or get_child_count() >= max_instances:
		return
	if difference > 0:
		spawn(&"heal_basic", ground_position(unit.global_position))
	if get_child_count() >= max_instances:
		return
	var label := Label3D.new()
	label.text = str(difference) if difference < 0 else "+%d" % difference
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 48
	label.pixel_size = 0.009
	label.modulate = Color(1, 0.8, 0.5) if difference < 0 else Color(0.4, 1, 0.6)
	add_child(label)
	label.global_position = unit.global_position + Vector3.UP * 1.4
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y + 0.65, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.3)
	tween.chain().tween_callback(label.queue_free)

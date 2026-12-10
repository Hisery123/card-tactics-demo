class_name VFXInstance
extends Node3D

const RADIAL = preload("res://shaders/vfx_radial.gdshader")
var elapsed: float = 0.0
var definition: VFXDefinition
var ring: MeshInstance3D
var material: ShaderMaterial
var motes: Array[MeshInstance3D] = []
var mote_material: StandardMaterial3D
var echo: MeshInstance3D

func play(data: VFXDefinition) -> void:
	definition = data
	ring = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * data.size * 2.0
	ring.mesh = quad
	ring.rotation.x = -PI / 2.0
	material = ShaderMaterial.new()
	material.shader = RADIAL
	material.set_shader_parameter("tint", data.tint)
	material.set_shader_parameter("arc", 1.0 if data.style == "slash" else 0.0)
	material.set_shader_parameter("burst", 1.0 if data.style == "burst" else 0.0)
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)
	if data.style == "burst":
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			ring.global_basis = camera.global_basis
	if data.style in ["heal", "buff", "debuff", "blink_in", "blink_out"]:
		echo = MeshInstance3D.new()
		echo.mesh = quad
		echo.rotation.x = -PI / 2
		echo.position.y = 0.08
		echo.material_override = material
		echo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(echo)
		mote_material = StandardMaterial3D.new()
		mote_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mote_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mote_material.albedo_color = data.tint.lightened(0.35)
		var mote_mesh := SphereMesh.new()
		mote_mesh.radius = 0.04
		mote_mesh.height = 0.15
		mote_mesh.radial_segments = 6
		mote_mesh.rings = 3
		for index in 6:
			var mote := MeshInstance3D.new()
			mote.mesh = mote_mesh
			mote.material_override = mote_material
			mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mote)
			motes.append(mote)
	if data.particle_count <= 0:
		return
	var sparks := CPUParticles3D.new()
	sparks.amount = maxi(data.particle_count, 1)
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	sparks.lifetime = data.duration
	sparks.direction = Vector3.DOWN if data.style == "debuff" else Vector3.UP
	if data.style == "debuff":
		sparks.position.y = 1.0
	sparks.spread = 140.0 if data.style == "burst" else 38.0
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 3.5 if data.style == "burst" else 1.6
	sparks.gravity = Vector3.DOWN * 3.0 if data.style == "burst" else Vector3.ZERO
	sparks.scale_amount_min = 0.045
	sparks.scale_amount_max = 0.095
	var mesh := SphereMesh.new()
	mesh.radial_segments = 6
	mesh.rings = 3
	sparks.mesh = mesh
	var spark_material := StandardMaterial3D.new()
	spark_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_material.albedo_color = data.tint
	spark_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = spark_material
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1, 1, 1, 0))
	sparks.color_ramp = gradient
	add_child(sparks)
	sparks.emitting = data.particle_count > 0

func _process(delta: float) -> void:
	if definition == null:
		return
	elapsed += delta
	var t := clampf(elapsed / maxf(definition.duration, 0.01), 0.0, 1.0)
	material.set_shader_parameter("progress", t)
	var s := lerpf(0.6, 1.0, t)
	if definition.style == "blink_out":
		s = lerpf(1.0, 0.1, t)
	ring.scale = Vector3.ONE * s
	if echo != null:
		echo.scale = Vector3.ONE * lerpf(0.85, 1.25, t)
		mote_material.albedo_color.a = sin(PI * t)
		for index in motes.size():
			var phase := TAU * float(index) / float(motes.size()) + t * 2.6
			var height := t * 1.4 if definition.style != "debuff" else (1.0-t) * 1.2
			motes[index].position = Vector3(cos(phase) * definition.size * 0.6, height, sin(phase) * definition.size * 0.6)
	if definition.style in ["slash", "burst"]:
		var camera := get_viewport().get_camera_3d()
		if camera != null:
			ring.global_basis = camera.global_basis.scaled(Vector3.ONE * s)
		if definition.style == "slash":
			ring.rotate_object_local(Vector3.FORWARD, t * 1.4)
	if t >= 1.0:
		queue_free()

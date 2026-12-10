class_name ProjectileVisual
extends Node3D

@onready var trail: MeshInstance3D = $Trail
@onready var visual_root: Node3D = $Visual
var points: Array[Vector3] = []
var material: StandardMaterial3D
@export var style: StringName = &"magic_bolt"

func _ready() -> void:
	material = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color(1, 0.8, 0.4) if style == &"arrow" else Color(0.3, 0.85, 1)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Author a replacement Mesh/Sprite3D below Visual to skip the procedural body.
	if visual_root.get_child_count() == 0:
		_build_body()
	# PLAYER_VFX: filled triangle ribbon, not a debug line. Its vertices are world-space.
	trail.mesh = ImmediateMesh.new()
	trail.material_override = material
	trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trail.top_level = true
	trail.global_transform = Transform3D.IDENTITY

func _build_body() -> void:
	var shaft := MeshInstance3D.new()
	if style == &"arrow":
		var body := CylinderMesh.new()
		body.top_radius = 0.025
		body.bottom_radius = 0.035
		body.height = 0.85
		body.radial_segments = 6
		shaft.mesh = body
		shaft.rotation.x = PI / 2
		var tip := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0
		cone.bottom_radius = 0.11
		cone.height = 0.24
		cone.radial_segments = 4
		tip.mesh = cone
		tip.rotation.x = -PI / 2
		tip.position.z = -0.5
		tip.material_override = material
		tip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual_root.add_child(tip)
	else:
		var core := SphereMesh.new()
		core.radius = 0.12
		core.height = 0.24
		core.radial_segments = 12
		core.rings = 6
		shaft.mesh = core
		shaft.scale = Vector3(1, 1, 2.8)
	shaft.material_override = material
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visual_root.add_child(shaft)

func _process(_delta: float) -> void:
	points.push_front(global_position)
	if points.size() > 9:
		points.pop_back()
	var mesh := trail.mesh as ImmediateMesh
	mesh.clear_surfaces()
	if points.size() < 2:
		return
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var side := global_basis.x * (0.045 if style == &"arrow" else 0.14)
	for index in points.size():
		var weight := 1.0 - float(index) / float(points.size())
		mesh.surface_set_color(Color(1, 1, 1, weight * 0.6))
		mesh.surface_add_vertex(points[index] + side * weight)
		mesh.surface_set_color(Color(1, 1, 1, weight * 0.6))
		mesh.surface_add_vertex(points[index] - side * weight)
	mesh.surface_end()

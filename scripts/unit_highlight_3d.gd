class_name UnitHighlight3D
extends Node3D

enum HighlightState {
	NONE,
	ALLY_HOVER,
	ALLY_SELECTED,
	ENEMY_HOVER,
	PREDICTED_HIT,
	LOCKED_TARGET
}

const SEGMENTS: int = 48

@export var selection_radius_override: float = 0.0
@export var ring_local_y: float = -0.96

var sources: Dictionary = {}
var collision_radius: float = 0.55
var ring_mesh := ImmediateMesh.new()
var overlay_material := StandardMaterial3D.new()
var ring_material := StandardMaterial3D.new()
var model_mesh: MeshInstance3D

@onready var ring: MeshInstance3D = $Ring


func _ready() -> void:
	model_mesh = get_parent().get_node_or_null("MeshInstance3D") as MeshInstance3D
	var collision := get_parent().get_node_or_null("CollisionShape3D") as CollisionShape3D
	if selection_radius_override > 0.0:
		collision_radius = selection_radius_override
	elif collision != null and collision.shape is CapsuleShape3D:
		collision_radius = collision.shape.radius
	elif collision != null and collision.shape is SphereShape3D:
		collision_radius = collision.shape.radius
	ring.position.y = ring_local_y
	ring.mesh = ring_mesh
	ring.material_override = ring_material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	overlay_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay_material.emission_enabled = true
	ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_material.emission_enabled = true
	_build_ring()
	_apply_state(HighlightState.NONE)


func set_highlight_source(
	source: StringName,
	state: HighlightState,
	enabled: bool = true
) -> void:
	if enabled and state != HighlightState.NONE:
		sources[source] = state
	else:
		sources.erase(source)
	_refresh_state()


func clear_highlight_source(source: StringName) -> void:
	sources.erase(source)
	_refresh_state()


func get_collision_radius() -> float:
	return collision_radius


func _refresh_state() -> void:
	var result := HighlightState.NONE
	for state_value in sources.values():
		result = maxi(result, int(state_value))
	_apply_state(result)


func _apply_state(state: HighlightState) -> void:
	visible = state != HighlightState.NONE
	if not visible:
		if model_mesh != null:
			model_mesh.material_overlay = null
		return
	var color := _get_state_color(state)
	ring_material.albedo_color = color
	ring_material.emission = color
	overlay_material.albedo_color = Color(color.r, color.g, color.b, 0.24)
	overlay_material.emission = Color(color.r, color.g, color.b, 1.0)
	overlay_material.emission_energy_multiplier = 0.45
	if model_mesh != null:
		model_mesh.material_overlay = overlay_material


func _get_state_color(state: HighlightState) -> Color:
	match state:
		HighlightState.ALLY_HOVER:
			return Color(0.25, 0.85, 1.0, 0.85)
		HighlightState.ALLY_SELECTED:
			return Color(0.25, 1.0, 0.55, 0.95)
		HighlightState.ENEMY_HOVER:
			return Color(1.0, 0.62, 0.2, 0.9)
		HighlightState.PREDICTED_HIT:
			return Color(1.0, 0.2, 0.2, 0.95)
		HighlightState.LOCKED_TARGET:
			return Color(0.85, 0.35, 1.0, 0.95)
	return Color.TRANSPARENT


func _build_ring() -> void:
	var outer_radius := collision_radius + 0.18
	var inner_radius := maxf(collision_radius + 0.08, 0.02)
	ring_mesh.clear_surfaces()
	ring_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(SEGMENTS):
		var angle_a := TAU * float(index) / float(SEGMENTS)
		var angle_b := TAU * float(index + 1) / float(SEGMENTS)
		var outer_a := Vector3(cos(angle_a) * outer_radius, 0.0, sin(angle_a) * outer_radius)
		var outer_b := Vector3(cos(angle_b) * outer_radius, 0.0, sin(angle_b) * outer_radius)
		var inner_a := Vector3(cos(angle_a) * inner_radius, 0.0, sin(angle_a) * inner_radius)
		var inner_b := Vector3(cos(angle_b) * inner_radius, 0.0, sin(angle_b) * inner_radius)
		ring_mesh.surface_add_vertex(inner_a)
		ring_mesh.surface_add_vertex(outer_a)
		ring_mesh.surface_add_vertex(outer_b)
		ring_mesh.surface_add_vertex(inner_a)
		ring_mesh.surface_add_vertex(outer_b)
		ring_mesh.surface_add_vertex(inner_b)
	ring_mesh.surface_end()

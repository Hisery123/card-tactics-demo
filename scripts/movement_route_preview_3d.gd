class_name MovementRoutePreview3D
extends Node3D


const GROUND_OFFSET: float = 0.14

var route_points: PackedVector3Array = PackedVector3Array()
var route_mesh := ImmediateMesh.new()

@onready var mesh_instance: MeshInstance3D = $MeshInstance3D


func _ready() -> void:
	mesh_instance.mesh = route_mesh
	visible = false


func set_route_points(points: PackedVector3Array) -> void:
	route_points = points.duplicate()
	route_mesh.clear_surfaces()
	if route_points.size() < 2:
		visible = false
		return

	global_position = Vector3(
		route_points[0].x,
		GROUND_OFFSET,
		route_points[0].z
	)
	route_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for point in route_points:
		route_mesh.surface_add_vertex(Vector3(
			point.x - route_points[0].x,
			0.0,
			point.z - route_points[0].z
		))
	route_mesh.surface_end()
	visible = true


func hide_route() -> void:
	visible = false

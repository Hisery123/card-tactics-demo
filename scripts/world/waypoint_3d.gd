class_name Waypoint3D
extends Interactable3D

signal waypoint_menu_requested(waypoint: Waypoint3D)
signal waypoint_activated(waypoint: Waypoint3D)

@export var waypoint_id: StringName


func _ready() -> void:
	if stable_id.is_empty():
		stable_id = waypoint_id
	super._ready()


func interact(_actor: PartyAvatar3D) -> void:
	if not WorldState.has_flag(WorldState.activated_waypoints, waypoint_id):
		WorldState.mark_flag(WorldState.activated_waypoints, waypoint_id)
		waypoint_activated.emit(self)
		if WorldState.activated_waypoints.size() >= 2:
			waypoint_menu_requested.emit(self)
		return
	if WorldState.activated_waypoints.size() >= 2:
		waypoint_menu_requested.emit(self)


func get_spawn_position() -> Vector3:
	return global_position + Vector3(0.0, 1.1, 1.4)

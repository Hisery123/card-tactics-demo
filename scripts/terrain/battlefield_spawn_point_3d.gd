@tool
class_name BattlefieldSpawnPoint3D
extends Marker3D

enum Team { PLAYER, ENEMY }

@export var spawn_id: StringName
@export var team: Team = Team.PLAYER
@export_range(0, 99, 1) var formation_index := 0


func _ready() -> void:
	add_to_group(&"battlefield_spawn_points")

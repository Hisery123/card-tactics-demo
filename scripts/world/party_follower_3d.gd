class_name PartyFollower3D
extends CharacterBody3D
## Visual-only companion that trails the party avatar during exploration, so
## the party looks the same in the world as it does in battle. It has no
## collision and no gameplay role; the character visual reads `is_moving` and
## `velocity` exactly as it does on a combatant.

@export var leader_path: NodePath
@export var follow_distance: float = 1.7
@export var move_speed: float = 6.0

var is_moving: bool = false

@onready var leader: Node3D = get_node_or_null(leader_path)


func _ready() -> void:
	top_level = true
	collision_layer = 0
	collision_mask = 0
	if leader != null:
		global_position = leader.global_position + Vector3(1.2, 0.0, 1.0)


func _physics_process(delta: float) -> void:
	if leader == null:
		return
	visible = leader.visible
	var offset := leader.global_position - global_position
	offset.y = 0.0
	var distance := offset.length()
	if distance > 12.0:
		global_position = leader.global_position + Vector3(1.2, 0.0, 1.0)   # teleports, scene changes
		is_moving = false
		velocity = Vector3.ZERO
		return
	is_moving = distance > follow_distance + (0.1 if not is_moving else -0.2)
	if not is_moving:
		velocity = Vector3.ZERO
		return
	velocity = offset / distance * minf(move_speed, (distance - follow_distance + 0.4) / maxf(delta, 0.0001))
	global_position += velocity * delta
	global_position.y = leader.global_position.y

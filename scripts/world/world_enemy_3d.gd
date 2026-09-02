class_name WorldEnemy3D
extends Node3D

enum Archetype { MELEE, RANGED, CONTROLLER }

@export var stable_enemy_id: StringName
@export var encounter_id: StringName
@export var archetype: Archetype = Archetype.MELEE
@export var combatant_node_name: StringName = &"Enemy3D"

var defeated: bool = false


func _ready() -> void:
	if WorldState.has_flag(WorldState.cleared_encounters, encounter_id):
		mark_defeated()


func set_combat_active(active: bool) -> void:
	if defeated:
		return
	visible = not active
	process_mode = Node.PROCESS_MODE_DISABLED if active else Node.PROCESS_MODE_INHERIT


func mark_defeated() -> void:
	defeated = true
	visible = false
	process_mode = Node.PROCESS_MODE_DISABLED

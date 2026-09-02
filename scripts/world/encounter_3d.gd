class_name Encounter3D
extends Area3D

signal combat_requested(encounter: Encounter3D)

enum EncounterState { IDLE, COMBAT_ACTIVE, CLEARED }

@export var encounter_id: StringName
@export_file("*.tscn") var battle_scene: String = "res://scenes/battlefield_25d.tscn"
@export var return_spawn_id: StringName = &"encounter_return"
@export var encounter_profile_id: StringName = &"default_2v3"
@export var in_place_combat: bool = false
@export var member_paths: Array[NodePath] = []
@export var reward_gold: int = 20
@export var reward_ore: int = 1

var triggered: bool = false
var state: EncounterState = EncounterState.IDLE
var members: Array[WorldEnemy3D] = []


func _ready() -> void:
	_resolve_members()
	body_entered.connect(_on_body_entered)
	_refresh_available()


func _on_body_entered(body: Node3D) -> void:
	if body is PartyAvatar3D:
		trigger()


func trigger() -> void:
	if triggered or WorldState.has_flag(WorldState.cleared_encounters, encounter_id):
		return
	triggered = true
	state = EncounterState.COMBAT_ACTIVE
	monitoring = false
	if in_place_combat:
		combat_requested.emit(self)
		return
	WorldState.begin_encounter(encounter_id, get_tree().current_scene.scene_file_path, return_spawn_id)
	get_tree().change_scene_to_file(battle_scene)


func mark_cleared() -> bool:
	if state == EncounterState.CLEARED or WorldState.has_flag(WorldState.cleared_encounters, encounter_id):
		return false
	triggered = true
	state = EncounterState.CLEARED
	monitoring = false
	visible = false
	for member in members:
		if is_instance_valid(member):
			member.mark_defeated()
	WorldState.mark_flag(WorldState.cleared_encounters, encounter_id)
	WorldState.add_gold(reward_gold)
	WorldState.add_resource(&"ore", reward_ore)
	return true


func reset_after_defeat() -> void:
	triggered = false
	state = EncounterState.IDLE
	monitoring = true
	visible = true
	set_members_combat_active(false)


func get_members() -> Array[WorldEnemy3D]:
	return members.duplicate()


func set_members_combat_active(active: bool) -> void:
	for member in members:
		if is_instance_valid(member):
			member.set_combat_active(active)


func _refresh_available() -> void:
	var cleared := WorldState.has_flag(WorldState.cleared_encounters, encounter_id)
	state = EncounterState.CLEARED if cleared else EncounterState.IDLE
	triggered = cleared
	monitoring = not cleared
	visible = not cleared
	if cleared:
		for member in members:
			if is_instance_valid(member):
				member.mark_defeated()


func _resolve_members() -> void:
	members.clear()
	for path in member_paths:
		var member := get_node_or_null(path) as WorldEnemy3D
		if member != null and member.encounter_id == encounter_id:
			members.append(member)

class_name Encounter3D
extends Area3D

@export var encounter_id: StringName
@export_file("*.tscn") var battle_scene: String = "res://scenes/battlefield_25d.tscn"
@export var return_spawn_id: StringName = &"encounter_return"
@export var encounter_profile_id: StringName = &"default_2v3"

var triggered: bool = false


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	_refresh_available()


func _on_body_entered(body: Node3D) -> void:
	if body is PartyAvatar3D:
		trigger()


func trigger() -> void:
	if triggered or WorldState.has_flag(WorldState.cleared_encounters, encounter_id):
		return
	triggered = true
	WorldState.begin_encounter(encounter_id, get_tree().current_scene.scene_file_path, return_spawn_id)
	get_tree().change_scene_to_file(battle_scene)


func _refresh_available() -> void:
	var cleared := WorldState.has_flag(WorldState.cleared_encounters, encounter_id)
	monitoring = not cleared
	visible = not cleared

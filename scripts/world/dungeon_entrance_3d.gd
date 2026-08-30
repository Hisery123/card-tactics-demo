class_name DungeonEntrance3D
extends Interactable3D

@export var dungeon_id: StringName
@export_file("*.tscn") var destination_scene: String
@export var destination_spawn_id: StringName = &"entrance_spawn"
@export var return_spawn_id: StringName = &"dungeon_entrance_return"


func interact(_actor: PartyAvatar3D) -> void:
	if destination_scene.is_empty():
		return
	WorldState.push_return_context(get_tree().current_scene.scene_file_path, return_spawn_id)
	WorldState.next_spawn_id = destination_spawn_id
	get_tree().change_scene_to_file(destination_scene)

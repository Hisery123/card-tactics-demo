class_name DungeonExit3D
extends Interactable3D

@export var dungeon_id: StringName


func interact(_actor: PartyAvatar3D) -> void:
	var context := WorldState.pop_return_context()
	var scene_path := str(context.get("scene_path", ""))
	if scene_path.is_empty():
		return
	WorldState.mark_flag(WorldState.cleared_dungeons, dungeon_id)
	WorldState.next_spawn_id = StringName(context.get("spawn_id", &""))
	get_tree().change_scene_to_file(scene_path)

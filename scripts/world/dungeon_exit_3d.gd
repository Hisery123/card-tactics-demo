class_name DungeonExit3D
extends Interactable3D

@export var dungeon_id: StringName
## When set, leaving after this encounter is cleared ends the demo instead of
## returning to the previous zone.
@export var completion_encounter_id: StringName
@export_file("*.tscn") var completion_scene: String


func get_interaction_prompt() -> String:
	if _completes_demo():
		return "%s（完成试玩）" % interaction_name
	return interaction_name


func interact(_actor: PartyAvatar3D) -> void:
	if _completes_demo():
		WorldState.mark_flag(WorldState.cleared_dungeons, dungeon_id)
		WorldState.mark_flag(WorldState.story_flags, &"demo_complete")
		get_tree().change_scene_to_file(completion_scene)
		return
	var context := WorldState.pop_return_context()
	var scene_path := str(context.get("scene_path", ""))
	if scene_path.is_empty():
		return
	WorldState.mark_flag(WorldState.cleared_dungeons, dungeon_id)
	WorldState.next_spawn_id = StringName(context.get("spawn_id", &""))
	get_tree().change_scene_to_file(scene_path)


func _completes_demo() -> bool:
	return (
		not completion_scene.is_empty()
		and not completion_encounter_id.is_empty()
		and WorldState.has_flag(WorldState.cleared_encounters, completion_encounter_id)
	)

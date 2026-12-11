class_name DemoObjective
extends Resource
## One step of the demo's guided path. It is complete when `key` is set in the
## named WorldState collection, so objectives only read existing progress data.

@export var title: String = ""
@export_enum("activated_waypoints", "cleared_encounters", "opened_chests", "harvested_resource_nodes", "cleared_dungeons", "story_flags") var collection: String = "story_flags"
@export var key: StringName


func is_complete() -> bool:
	var data: Variant = WorldState.get(collection)
	return data is Dictionary and (data as Dictionary).has(key)

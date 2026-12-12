class_name ForestTrialConfig
extends RefCounted
## Line-up chosen in the forest trial menu. Static so it survives the scene
## change into the battle and a retry; it is not saved to disk.

static var hero_ids: Array[StringName] = [&"weaver"]
static var encounter_id: StringName = &"solo_wolf"

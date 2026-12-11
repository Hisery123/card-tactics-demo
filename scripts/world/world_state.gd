extends Node

signal state_changed

var current_zone_id: StringName = &""
var gold: int = 0
var resources: Dictionary = {"ore": 0, "debug_supply": 0}
var opened_chests: Dictionary = {}
var harvested_resource_nodes: Dictionary = {}
var activated_waypoints: Dictionary = {}
var cleared_encounters: Dictionary = {}
var cleared_dungeons: Dictionary = {}
var pending_encounter_id: StringName = &""
var return_scene_path: String = ""
var return_spawn_id: StringName = &""
var next_spawn_id: StringName = &""
var return_context_stack: Array[Dictionary] = []
## Free-form progress markers (tutorials seen, zones visited, demo finished).
var story_flags: Dictionary = {}
## Seconds spent in gameplay scenes since the current game started.
var play_time_seconds: float = 0.0
var play_time_running: bool = false


func _process(delta: float) -> void:
	if play_time_running and not get_tree().paused:
		play_time_seconds += delta


## Restores the fresh-session state. Called when a new game starts.
func reset() -> void:
	current_zone_id = &""
	gold = 0
	resources = {"ore": 0, "debug_supply": 0}
	opened_chests = {}
	harvested_resource_nodes = {}
	activated_waypoints = {}
	cleared_encounters = {}
	cleared_dungeons = {}
	pending_encounter_id = &""
	return_scene_path = ""
	return_spawn_id = &""
	next_spawn_id = &""
	return_context_stack = []
	story_flags = {}
	play_time_seconds = 0.0
	play_time_running = false
	state_changed.emit()


func add_gold(amount: int) -> void:
	gold = maxi(gold + amount, 0)
	state_changed.emit()


func spend_gold(amount: int) -> bool:
	if amount < 0 or gold < amount:
		return false
	gold -= amount
	state_changed.emit()
	return true


func add_resource(resource_id: StringName, amount: int) -> void:
	resources[resource_id] = maxi(int(resources.get(resource_id, 0)) + amount, 0)
	state_changed.emit()


func mark_flag(collection: Dictionary, stable_id: StringName) -> void:
	if stable_id.is_empty():
		return
	collection[stable_id] = true
	state_changed.emit()


func has_flag(collection: Dictionary, stable_id: StringName) -> bool:
	return bool(collection.get(stable_id, false))


func push_return_context(scene_path: String, spawn_id: StringName) -> void:
	return_context_stack.append({"scene_path": scene_path, "spawn_id": spawn_id})
	_sync_return_fields()


func pop_return_context() -> Dictionary:
	if return_context_stack.is_empty():
		return {}
	var result: Dictionary = return_context_stack.pop_back()
	_sync_return_fields()
	return result


func begin_encounter(encounter_id: StringName, scene_path: String, spawn_id: StringName) -> void:
	pending_encounter_id = encounter_id
	push_return_context(scene_path, spawn_id)


func finish_encounter(player_victory: bool) -> Dictionary:
	if player_victory and not pending_encounter_id.is_empty():
		mark_flag(cleared_encounters, pending_encounter_id)
	pending_encounter_id = &""
	return pop_return_context()


func _sync_return_fields() -> void:
	if return_context_stack.is_empty():
		return_scene_path = ""
		return_spawn_id = &""
		return
	var context: Dictionary = return_context_stack.back()
	return_scene_path = str(context.get("scene_path", ""))
	return_spawn_id = StringName(context.get("spawn_id", &""))

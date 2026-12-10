class_name BattleReturnAdapter25D
extends Node

@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")

@onready var battle_manager: BattleManager25D = get_node(battle_manager_path)
var return_started: bool = false


func _ready() -> void:
	battle_manager.battle_state_changed.connect(_on_battle_state_changed)


func _on_battle_state_changed() -> void:
	if return_started or WorldState.pending_encounter_id.is_empty() or not battle_manager.get_is_battle_ended():
		return
	return_started = true
	var battle_ui := get_node_or_null("../BattleUI25D")
	if battle_ui != null and battle_ui.has_signal(&"result_acknowledged"):
		await battle_ui.result_acknowledged
	var player_victory := false
	for combatant in battle_manager.player_combatants:
		if is_instance_valid(combatant) and combatant.is_alive():
			player_victory = true
			break
	var context := WorldState.finish_encounter(player_victory)
	var scene_path := str(context.get("scene_path", ""))
	if scene_path.is_empty():
		return
	WorldState.next_spawn_id = StringName(context.get("spawn_id", &""))
	get_tree().call_deferred(&"change_scene_to_file", scene_path)

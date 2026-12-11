class_name CombatAudioDirector
extends Node
## Plays combat sound effects from what the battle already reports (resolver
## presentation stages, health / death signals, battle state). Listens only.

@export var resolver_path: NodePath = NodePath("../CardEffectResolver3D")
@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")

var _manager: Node
var _last_health: Dictionary = {}
var _was_resolving: bool = false
var _result_played: bool = false


func _ready() -> void:
	var resolver := get_node_or_null(resolver_path)
	if resolver != null and resolver.has_signal(&"presentation_requested"):
		resolver.connect(&"presentation_requested", _on_presentation)
	_manager = get_node_or_null(battle_manager_path)
	if _manager == null:
		return
	_manager.connect(&"battle_state_changed", _on_battle_state_changed)
	var combatants: Array = []
	combatants.append_array(_manager.get("player_combatants"))
	combatants.append_array(_manager.get("enemy_combatants"))
	for combatant: Node3D in combatants:
		_last_health[combatant] = int(combatant.call("get_current_hp"))
		combatant.connect("health_changed", _on_health_changed.bind(combatant))
		combatant.connect("died", AudioManager.play_sfx.bind(&"death", 0.0, 0.08, 0.1))


func _on_presentation(stage: StringName, command: CardCommand, _target: Node3D, _origin: Vector3) -> void:
	var card := command.card_data if command != null else null
	match stage:
		&"attack":
			AudioManager.play_sfx(&"attack_swing")
		&"cast":
			var uses_arrows := card != null and card.projectile_vfx == &"arrow"
			AudioManager.play_sfx(&"bow_shot" if uses_arrows else &"magic_cast")
		&"impact", &"projectile_contact":
			AudioManager.play_sfx(&"hit_impact", 0.0, 0.08, 0.06)
		&"impact_feedback":
			if card != null and (card.control_effect != CardData.ControlEffect.NONE or card.slow_move_multiplier < 0.999):
				AudioManager.play_sfx(&"status_apply", -3.0, 0.05, 0.15)
		&"blink_out":
			AudioManager.play_sfx(&"blink")


func _on_health_changed(current: int, _maximum: int, combatant: Node3D) -> void:
	var previous := int(_last_health.get(combatant, current))
	_last_health[combatant] = current
	if current < previous and current > 0:
		AudioManager.play_sfx(&"hurt", -2.0, 0.1, 0.08)


func _on_battle_state_changed() -> void:
	var resolving := bool(_manager.call("get_is_resolving"))
	if resolving and not _was_resolving:
		AudioManager.play_sfx(&"round_start")
	_was_resolving = resolving
	if bool(_manager.call("get_is_battle_ended")) and not _result_played:
		_result_played = true
		var players_alive := false
		for combatant in _manager.get("player_combatants"):
			if is_instance_valid(combatant) and combatant.is_alive():
				players_alive = true
		AudioManager.play_stinger(&"stinger_victory" if players_alive else &"stinger_defeat")

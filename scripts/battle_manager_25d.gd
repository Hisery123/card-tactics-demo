class_name BattleManager25D
extends Node

signal battle_state_changed
signal round_rejected(reason: String)
signal all_combatant_commands_completed
## A combatant joined mid-battle (summon).
signal roster_changed

enum BattlePhase { PLANNING, RESOLVING_BEAT_1, RESOLVING_BEAT_2, BATTLE_ENDED }

@export var resolver_path: NodePath = NodePath("../CardEffectResolver3D")
@export var player_combatant_paths: Array[NodePath] = []
@export var enemy_combatant_paths: Array[NodePath] = []
@export var player_planning_controller_paths: Array[NodePath] = []
@export var enemy_ai_controller_paths: Array[NodePath] = []

@onready var resolver: CardEffectResolver3D = get_node(resolver_path)
## Optional class / enemy rules. Absent in legacy battles.
@onready var ability_system: AbilitySystem = get_node_or_null("../AbilitySystem") as AbilitySystem

var player_combatants: Array[Player25D] = []
var enemy_combatants: Array[Enemy25D] = []
var player_planning_controllers: Array[PlanningController3D] = []
var enemy_ai_controllers: Array[EnemyAIController3D] = []
var current_beat_index: int = -1
var is_resolving: bool = false
var current_phase: BattlePhase = BattlePhase.PLANNING
var pending_damage: Dictionary = {}
var _pending_chain_count: int = 0


func _ready() -> void:
	resolver.damage_requested.connect(_on_damage_requested)
	for path in player_combatant_paths:
		var combatant := get_node(path) as Player25D
		if combatant != null:
			player_combatants.append(combatant)
	for path in enemy_combatant_paths:
		var combatant := get_node(path) as Enemy25D
		if combatant != null:
			enemy_combatants.append(combatant)
	for path in player_planning_controller_paths:
		var controller := get_node(path) as PlanningController3D
		if controller != null:
			player_planning_controllers.append(controller)
	for path in enemy_ai_controller_paths:
		var controller := get_node(path) as EnemyAIController3D
		if controller != null:
			enemy_ai_controllers.append(controller)


func start_round() -> bool:
	if is_resolving or get_is_battle_ended():
		return false
	var invalid_reason := get_player_plans_invalid_reason()
	if not invalid_reason.is_empty():
		round_rejected.emit(invalid_reason)
		return false
	for ai in enemy_ai_controllers:
		ai.plan_round()
	if _find_unsupported_command() != null:
		round_rejected.emit("2.5D存在尚未支持的卡牌效果")
		return false

	for controller in player_planning_controllers:
		controller.set_planning_locked(true)
	for ai in enemy_ai_controllers:
		ai.set_plans_locked(true)
	if ability_system != null:
		ability_system.begin_round()
	is_resolving = true
	current_beat_index = 0
	current_phase = BattlePhase.RESOLVING_BEAT_1
	battle_state_changed.emit()
	_run_round()
	return true


func get_player_plans_invalid_reason() -> String:
	for index in range(mini(player_combatants.size(), player_planning_controllers.size())):
		var combatant := player_combatants[index]
		if not _is_alive(combatant):
			continue
		var reason := player_planning_controllers[index].get_active_plan_invalid_reason()
		if not reason.is_empty():
			return "%s：%s" % [combatant.combatant_label, reason]
	return ""


func are_player_plans_valid() -> bool:
	return get_player_plans_invalid_reason().is_empty()


func _run_round() -> void:
	for beat_index in range(PlanningController3D.ACTIVE_BEAT_COUNT):
		await _resolve_beat(beat_index)
		if _update_battle_end_state():
			break
	_finish_round()


func _resolve_beat(beat_index: int) -> void:
	current_beat_index = beat_index
	current_phase = BattlePhase.RESOLVING_BEAT_1
	battle_state_changed.emit()
	pending_damage.clear()
	resolver.begin_beat()
	var chains := _get_active_chains(beat_index)
	_pending_chain_count = chains.size()
	if _pending_chain_count == 0:
		all_combatant_commands_completed.emit()
	else:
		for chain in chains:
			_run_commands_deferred(
				str(chain.get("label", "Combatant")),
				chain.get("commands", []) as Array[CardCommand]
			)
	await all_combatant_commands_completed
	await _wait_for_effects()
	await get_tree().physics_frame
	# 锁定攻击可能在最后一帧命中并触发延迟事件，再等一次。
	resolver.end_beat()
	await _wait_for_effects()
	if ability_system != null:
		ability_system.beat_end_before_damage()
	_apply_pending_damage()
	if ability_system != null:
		# 拍末先扣伤，存活者才回复。
		ability_system.beat_end_after_damage()
	_clear_beat_temporary_effects()


func _wait_for_effects() -> void:
	await resolver.wait_for_active_blocking_effects()
	while ability_system != null and (
		not ability_system.is_idle() or not resolver.active_projectiles.is_empty()
	):
		await ability_system.wait_until_idle()
		await resolver.wait_for_active_blocking_effects()


## Adds a combatant created during the battle. It plans from the next round.
func register_enemy(combatant: Enemy25D, ai: EnemyAIController3D) -> void:
	if combatant != null and not enemy_combatants.has(combatant):
		enemy_combatants.append(combatant)
	if ai != null and not enemy_ai_controllers.has(ai):
		enemy_ai_controllers.append(ai)
	roster_changed.emit()


func _get_active_chains(beat_index: int) -> Array[Dictionary]:
	var chains: Array[Dictionary] = []
	for index in range(mini(player_combatants.size(), player_planning_controllers.size())):
		var combatant := player_combatants[index]
		var commands := player_planning_controllers[index].get_beat_commands(beat_index)
		if _is_alive(combatant) and not commands.is_empty():
			chains.append({"label": combatant.combatant_label, "commands": commands})
	for ai in enemy_ai_controllers:
		var plan := ai.get_beat_plan(beat_index)
		if _is_alive(ai.enemy) and plan != null and plan.get_command_count() > 0:
			chains.append({"label": ai.enemy.combatant_label, "commands": plan.get_commands()})
	return chains


func _run_commands_deferred(label: String, commands: Array[CardCommand]) -> void:
	call_deferred(&"_run_commands", label, commands)


func _run_commands(label: String, commands: Array[CardCommand]) -> void:
	for command in commands:
		if command == null or not _is_alive(command.caster):
			if command != null:
				command.cancel()
			continue
		if _consume_command_skip(command):
			command.skip()
			continue
		await resolver.execute_command(command)
	_pending_chain_count -= 1
	if _pending_chain_count == 0:
		all_combatant_commands_completed.emit()


func _consume_command_skip(command: CardCommand) -> bool:
	return (
		is_instance_valid(command.caster)
		and command.caster.has_method("consume_skip_next_command")
		and bool(command.caster.call("consume_skip_next_command"))
	)


func _on_damage_requested(target: Node, amount: int, _command: CardCommand) -> void:
	if not is_instance_valid(target) or amount <= 0:
		return
	var final_amount := amount
	if ability_system != null:
		final_amount = ability_system.modify_incoming_damage(target, amount, _command)
	if final_amount > 0:
		pending_damage[target] = int(pending_damage.get(target, 0)) + final_amount


func _apply_pending_damage() -> void:
	var snapshot := pending_damage.duplicate()
	pending_damage.clear()
	for target in snapshot:
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.call("take_damage", int(snapshot[target]))


func _clear_beat_temporary_effects() -> void:
	var combatants: Array[Node] = []
	combatants.append_array(player_combatants)
	combatants.append_array(enemy_combatants)
	for combatant in combatants:
		if is_instance_valid(combatant) and combatant.has_method("clear_beat_temporary_effects"):
			combatant.call("clear_beat_temporary_effects")


func _update_battle_end_state() -> bool:
	var players_alive := _has_alive(player_combatants)
	var enemies_alive := _has_alive(enemy_combatants)
	if not players_alive or not enemies_alive:
		current_phase = BattlePhase.BATTLE_ENDED
		return true
	return false


func _has_alive(combatants: Array) -> bool:
	for combatant in combatants:
		if _is_alive(combatant):
			return true
	return false


func _is_alive(combatant: Node) -> bool:
	return is_instance_valid(combatant) and combatant.has_method("is_alive") and bool(combatant.call("is_alive"))


func _finish_round() -> void:
	if ability_system != null:
		ability_system.end_round()
	for controller in player_planning_controllers:
		controller.clear_resolved_planning()
		controller.set_planning_locked(false)
	for ai in enemy_ai_controllers:
		ai.clear_resolved_plans()
		ai.set_plans_locked(false)
	is_resolving = false
	current_beat_index = -1
	if current_phase != BattlePhase.BATTLE_ENDED:
		current_phase = BattlePhase.PLANNING
	battle_state_changed.emit()


func _find_unsupported_command() -> CardCommand:
	for controller in player_planning_controllers:
		for command in controller.get_beat_commands(0):
			if not resolver.supports_command(command):
				return command
	for ai in enemy_ai_controllers:
		for command in ai.get_beat_plan(0).get_commands():
			if not resolver.supports_command(command):
				return command
	return null


func get_is_resolving() -> bool:
	return is_resolving


func get_is_battle_ended() -> bool:
	return current_phase == BattlePhase.BATTLE_ENDED


func get_phase_text() -> String:
	if current_phase == BattlePhase.BATTLE_ENDED:
		if not _has_alive(player_combatants) and not _has_alive(enemy_combatants):
			return "双方同归于尽"
		return "玩家胜利" if _has_alive(player_combatants) else "敌人胜利"
	return "结算：行动拍1" if is_resolving else "规划"

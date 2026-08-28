class_name BattleManager25D
extends Node


signal battle_state_changed
signal round_rejected(reason: String)
signal all_side_commands_completed

enum BattlePhase {
	PLANNING,
	RESOLVING_BEAT_1,
	RESOLVING_BEAT_2,
	BATTLE_ENDED,
}

@export var planning_controller_path: NodePath = NodePath(
	"../PlanningController3D"
)
@export var enemy_ai_controller_path: NodePath = NodePath(
	"../EnemyAIController3D"
)
@export var resolver_path: NodePath = NodePath(
	"../CardEffectResolver3D"
)
@export var player_path: NodePath = NodePath("../Player3D")
@export var enemy_path: NodePath = NodePath("../Enemy3D")

@onready var planning_controller: PlanningController3D = get_node(
	planning_controller_path
)
@onready var enemy_ai_controller: EnemyAIController3D = get_node(
	enemy_ai_controller_path
)
@onready var resolver: CardEffectResolver3D = get_node(resolver_path)
@onready var player: Player25D = get_node(player_path)
@onready var enemy: Enemy25D = get_node(enemy_path)

var current_beat_index: int = -1
var is_resolving: bool = false
var current_phase: BattlePhase = BattlePhase.PLANNING
var pending_damage: Dictionary = {}
var _pending_side_count: int = 0


func _ready() -> void:
	resolver.damage_requested.connect(_on_damage_requested)


func start_round() -> bool:
	if (
		is_resolving
		or get_is_battle_ended()
		or planning_controller.get_planned_command_count() == 0
	):
		return false
	if _find_unsupported_command() != null:
		round_rejected.emit("2.5D存在尚未支持的卡牌效果")
		return false

	planning_controller.set_planning_locked(true)
	enemy_ai_controller.set_plans_locked(true)
	is_resolving = true
	current_beat_index = 0
	current_phase = BattlePhase.RESOLVING_BEAT_1
	battle_state_changed.emit()
	_run_round()
	return true


func _run_round() -> void:
	for beat_index in range(PlanningController3D.BEAT_COUNT):
		await _resolve_beat(beat_index)
		if _update_battle_end_state():
			break
	_finish_round()


func _resolve_beat(beat_index: int) -> void:
	current_beat_index = beat_index
	current_phase = (
		BattlePhase.RESOLVING_BEAT_1
		if beat_index == 0
		else BattlePhase.RESOLVING_BEAT_2
	)
	battle_state_changed.emit()
	pending_damage.clear()
	resolver.begin_beat()
	print("[Beat %d] START" % (beat_index + 1))

	# 双方序列都先启动到各自的第一个await，再统一等待。
	# TODO: 同拍双方Instant的交织顺序留给Instant阶段定义。
	_pending_side_count = 2
	_run_side_commands_deferred(
		"PLAYER",
		planning_controller.get_beat_commands(beat_index)
	)
	_run_side_commands_deferred(
		"ENEMY",
		enemy_ai_controller.get_beat_plan(beat_index).get_commands()
	)
	await all_side_commands_completed
	print("[Beat %d] BLOCKING COMPLETE" % (beat_index + 1))

	await get_tree().physics_frame
	resolver.end_beat()
	print("[Beat %d] CLOSE ATTACK WINDOWS" % (beat_index + 1))
	_apply_pending_damage()
	print("[Beat %d] APPLY DAMAGE" % (beat_index + 1))
	print("[Beat %d] END" % (beat_index + 1))


func _run_side_commands_deferred(
	side: String,
	commands: Array[CardCommand]
) -> void:
	call_deferred(&"_run_side_commands", side, commands)


func _run_side_commands(side: String, commands: Array[CardCommand]) -> void:
	for command in commands:
		_print_command_start(side, command)
		await resolver.execute_command(command)
		_print_command_complete(side, command)
	_pending_side_count -= 1
	if _pending_side_count == 0:
		all_side_commands_completed.emit()


func _print_command_start(side: String, command: CardCommand) -> void:
	if command == null or command.card_data == null:
		return
	print("%s START %s" % [side, _effect_name(command)])


func _print_command_complete(side: String, command: CardCommand) -> void:
	if command == null or command.card_data == null:
		return
	if command.card_data.effect_type == CardData.EffectType.LOCKED_ATTACK:
		return
	print("%s %s COMPLETE" % [side, _effect_name(command)])


func _effect_name(command: CardCommand) -> String:
	match command.card_data.effect_type:
		CardData.EffectType.MOVE:
			return "MOVE"
		CardData.EffectType.LOCKED_ATTACK:
			return "LOCKED_ATTACK"
		CardData.EffectType.PROJECTILE:
			return "PROJECTILE"
	return "UNKNOWN"


func _on_damage_requested(
	target: Node,
	amount: int,
	_source_command: CardCommand
) -> void:
	if not is_instance_valid(target) or amount <= 0:
		return
	pending_damage[target] = int(pending_damage.get(target, 0)) + amount


func _apply_pending_damage() -> void:
	# 先冻结所有总伤害，再逐个应用；先死亡的单位不会取消另一方
	# 在本拍已经成立的伤害，因此允许Double KO。
	var damage_snapshot := pending_damage.duplicate()
	pending_damage.clear()
	for target in damage_snapshot:
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.take_damage(int(damage_snapshot[target]))


func _update_battle_end_state() -> bool:
	if player.is_defeated() or enemy.is_defeated():
		current_phase = BattlePhase.BATTLE_ENDED
		return true
	return false


func _finish_round() -> void:
	planning_controller.clear_resolved_planning()
	enemy_ai_controller.clear_resolved_plans()
	planning_controller.set_planning_locked(false)
	enemy_ai_controller.set_plans_locked(false)
	is_resolving = false
	current_beat_index = -1
	if current_phase != BattlePhase.BATTLE_ENDED:
		current_phase = BattlePhase.PLANNING
	battle_state_changed.emit()


func _find_unsupported_command() -> CardCommand:
	for beat_index in range(PlanningController3D.BEAT_COUNT):
		for command in planning_controller.get_beat_commands(beat_index):
			if not resolver.supports_command(command):
				return command
		for command in enemy_ai_controller.get_beat_plan(beat_index).get_commands():
			if not resolver.supports_command(command):
				return command
	return null


func get_is_resolving() -> bool:
	return is_resolving


func get_is_battle_ended() -> bool:
	return current_phase == BattlePhase.BATTLE_ENDED


func get_phase_text() -> String:
	match current_phase:
		BattlePhase.RESOLVING_BEAT_1:
			return "结算：行动拍1"
		BattlePhase.RESOLVING_BEAT_2:
			return "结算：行动拍2"
		BattlePhase.BATTLE_ENDED:
			if player.is_defeated() and enemy.is_defeated():
				return "双方同归于尽"
			if enemy.is_defeated():
				return "玩家胜利"
			return "敌人胜利"
	return "规划"

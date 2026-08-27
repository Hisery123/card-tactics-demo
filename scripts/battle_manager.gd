extends Node


signal battle_state_changed
signal blocking_actions_completed


enum BattlePhase {
	PLANNING,
	RESOLVING_SLOT_1,
	RESOLVING_SLOT_2,
	BATTLE_ENDED
}


const ACTION_SLOT_COUNT: int = 2


@onready var player = $"../Player"
@onready var enemy = $"../Enemy"

@onready var card_effect_resolver: CardEffectResolver = (
	$"../CardEffectResolver"
)


var current_phase: BattlePhase = BattlePhase.PLANNING
var current_action_slot: int = -1
var is_resolving: bool = false

var player_commands: Array[CardCommand] = []
var enemy_actions: Array[Dictionary] = []

# 当前行动拍里仍未完成的移动或弹体行动。
var active_blocking_actors: Dictionary = {}

# 当前行动拍产生的伤害先存放在这里，拍末统一结算。
var pending_damage: Dictionary = {}


func _ready() -> void:
	player.action_finished.connect(
		_on_actor_action_finished
	)

	enemy.action_finished.connect(
		_on_actor_action_finished
	)

	player.died.connect(
		_on_combatant_died
	)

	enemy.died.connect(
		_on_combatant_died
	)

	print("BattleManager 已启动")
	print("当前阶段：规划阶段")


# ---------- 开始一轮 ----------

func start_round() -> void:
	if is_resolving:
		return

	if get_is_battle_ended():
		return

	if player.get_planned_action_count() == 0:
		return

	player_commands = player.consume_planned_commands()
	enemy_actions = enemy.plan_round()

	is_resolving = true
	current_action_slot = 0
	current_phase = BattlePhase.RESOLVING_SLOT_1

	player.begin_resolution()
	enemy.begin_resolution()

	battle_state_changed.emit()

	# 异步流程会运行到第一次 await，然后把控制权交还给界面。
	run_round()


func run_round() -> void:
	for slot_index in range(ACTION_SLOT_COUNT):
		if check_battle_finished():
			break

		current_action_slot = slot_index

		if slot_index == 0:
			current_phase = BattlePhase.RESOLVING_SLOT_1
		else:
			current_phase = BattlePhase.RESOLVING_SLOT_2

		battle_state_changed.emit()

		await resolve_action_slot(slot_index)

		if check_battle_finished():
			break

	finish_round()


# ---------- 结算一个行动槽 ----------

func resolve_action_slot(slot_index: int) -> void:
	pending_damage.clear()
	active_blocking_actors.clear()

	var player_command: CardCommand = get_command_at(
		player_commands,
		slot_index
	)

	var enemy_action: Dictionary = get_action_at(
		enemy_actions,
		slot_index
	)

	# 先登记哪些行动需要等待，避免动作瞬间完成时漏掉信号。
	if can_actor_act(player):
		if card_effect_resolver.is_command_blocking(
			player_command
		):
			active_blocking_actors[player] = true

	if can_actor_act(enemy):
		if enemy.is_action_blocking(enemy_action):
			active_blocking_actors[enemy] = true

	# 双方在同一个行动拍开始行动。
	if can_actor_act(player):
		card_effect_resolver.execute_command(
			player_command
		)

	if can_actor_act(enemy):
		enemy.execute_managed_action(enemy_action)

	# 等待这一拍里的移动与弹体全部结束。
	if not active_blocking_actors.is_empty():
		await blocking_actions_completed

	# 再等一个物理帧，确保攻击窗口能检查到最终位置。
	await get_tree().physics_frame

	if is_instance_valid(player):
		player.end_action_beat()

	if is_instance_valid(enemy):
		enemy.end_action_beat()

	# 所有命中伤害在拍末一起扣除。
	apply_pending_damage()

	card_effect_resolver.finish_command(
		player_command
	)

	battle_state_changed.emit()

	# 给两个行动拍之间留一点视觉停顿。
	await get_tree().create_timer(0.25).timeout


func get_command_at(
	commands: Array[CardCommand],
	slot_index: int
) -> CardCommand:
	if (
		slot_index < 0
		or slot_index >= commands.size()
	):
		return null

	return commands[slot_index]


func get_action_at(
	actions: Array[Dictionary],
	slot_index: int
) -> Dictionary:
	if (
		slot_index < 0
		or slot_index >= actions.size()
	):
		return {}

	return actions[slot_index]


func can_actor_act(actor: Node) -> bool:
	if not is_instance_valid(actor):
		return false

	if actor.has_method("get_is_defeated"):
		if actor.get_is_defeated():
			return false

	return true


func _on_actor_action_finished(actor: Node) -> void:
	if not active_blocking_actors.has(actor):
		return

	active_blocking_actors.erase(actor)

	if active_blocking_actors.is_empty():
		blocking_actions_completed.emit()


# ---------- 拍末统一伤害 ----------

func queue_damage(
	target: Node,
	damage_amount: int
) -> void:
	if damage_amount <= 0:
		return

	if not is_instance_valid(target):
		return

	var old_damage: int = int(
		pending_damage.get(target, 0)
	)

	pending_damage[target] = (
		old_damage + damage_amount
	)


func apply_pending_damage() -> void:
	if pending_damage.is_empty():
		return

	# 先把本拍所有伤害完整复制出来，再开始扣血。
	# 因此不会因为某个单位先死亡，就取消另一个单位已经命中的攻击。
	var damage_snapshot: Dictionary = (
		pending_damage.duplicate()
	)

	pending_damage.clear()

	for target in damage_snapshot.keys():
		if not is_instance_valid(target):
			continue

		var total_damage: int = int(
			damage_snapshot[target]
		)

		if target.has_method("apply_damage_immediately"):
			target.apply_damage_immediately(
				total_damage
			)


# ---------- 一轮结束与胜负 ----------

func finish_round() -> void:
	is_resolving = false
	current_action_slot = -1

	var battle_finished: bool = (
		check_battle_finished()
	)

	if not battle_finished:
		current_phase = BattlePhase.PLANNING

	if is_instance_valid(player):
		player.end_resolution()

	if is_instance_valid(enemy):
		enemy.end_resolution()

	battle_state_changed.emit()


func check_battle_finished() -> bool:
	var player_dead: bool = (
		not is_instance_valid(player)
		or player.get_is_defeated()
	)

	var enemy_dead: bool = (
		not is_instance_valid(enemy)
		or enemy.get_is_defeated()
	)

	if player_dead or enemy_dead:
		current_phase = BattlePhase.BATTLE_ENDED
		return true

	return false


func _on_combatant_died() -> void:
	battle_state_changed.emit()


# ---------- 提供给其他脚本读取 ----------

func get_is_resolving() -> bool:
	return is_resolving


func get_is_battle_ended() -> bool:
	return current_phase == BattlePhase.BATTLE_ENDED


func get_current_slot() -> int:
	return current_action_slot


func get_phase_text() -> String:
	match current_phase:
		BattlePhase.PLANNING:
			return "阶段：规划"

		BattlePhase.RESOLVING_SLOT_1:
			return "阶段：结算行动槽1"

		BattlePhase.RESOLVING_SLOT_2:
			return "阶段：结算行动槽2"

		BattlePhase.BATTLE_ENDED:
			var player_dead: bool = (
				not is_instance_valid(player)
				or player.get_is_defeated()
			)

			var enemy_dead: bool = (
				not is_instance_valid(enemy)
				or enemy.get_is_defeated()
			)

			if player_dead and enemy_dead:
				return "战斗结束：双方同时倒下"

			if enemy_dead:
				return "战斗结束：玩家获胜"

			return "战斗结束：敌人获胜"

	return "阶段：未知"

extends CharacterBody2D


signal action_state_changed
signal aim_preview_changed(state: Dictionary)

# 盖牌槽同步信号。
signal planned_action_committed(slot_index: int, command: CardCommand)
signal planned_action_removed(slot_index: int)
signal planned_actions_cleared
signal planned_slots_swapped
signal health_changed(current_health: int, max_health: int)
signal died
signal action_finished(actor: Node)


enum ActionType {
	MOVE,
	ATTACK,
	EZ_Q
}


const EMPTY_ACTION: int = -1



# ---------- 基础数值 ----------

@export var max_health: int = 20
@export var enable_health_debug_keys: bool = true

@export var move_speed: float = 300.0
@export var stopping_distance: float = 4.0
@export var max_move_distance: float = 260.0

@export var attack_range_distance: float = 210.0
@export var attack_damage: int = 6

@export var ez_q_range: float = 900.0
@export var ez_q_damage: int = 5
@export var ez_q_speed: float = 700.0

@export var circle_segments: int = 64


# ---------- 场景节点 ----------

@onready var battle_manager = $"../BattleManager"
@onready var health_label: Label = $HealthLabel

@onready var move_range: Polygon2D = $MoveRange
@onready var attack_range: Polygon2D = $AttackRange

@onready var target_marker_1: Polygon2D = $"../TargetMarker1"
@onready var target_marker_2: Polygon2D = $"../TargetMarker2"

@onready var plan_line: Line2D = $"../PlanLine"
@onready var skill_aim_line: Line2D = $"../SkillAimLine"

@onready var enemy: Area2D = $"../Enemy"


# ---------- 当前状态 ----------

var current_health: int = 0
var is_defeated: bool = false

var selected_action: int = EMPTY_ACTION

# 当前被实体CardView选中的CardData。
var selected_card_data: CardData = null

# 旧BattleManager暂时仍读取Dictionary。
# 下一阶段CardEffectResolver完成后会删除这一层兼容数据。
var planned_actions: Array[Dictionary] = []

# 新的真实命令快照。
var planned_commands: Array[CardCommand] = []

# 当前卡牌仪表盘状态，用于在右键确认瞬间冻结。
var current_aim_state: Dictionary = {
	"active": false
}

var target_position: Vector2

# 由 BattleManager 控制整个结算阶段。
var is_executing: bool = false

# 当前是否正在执行一个需要等待完成的移动行动。
var is_moving: bool = false

var status_message: String = ""

# 普通攻击牌在整拍内持续等待锁定目标进入范围。
var attack_window_open: bool = false
var active_attack_target: Node2D = null
var attack_triggered: bool = false

# 由CardEffectResolver在每条攻击Command开始时写入。
var active_attack_range_distance: float = 0.0
var active_attack_damage: int = 0


func _ready() -> void:
	current_health = max_health
	update_health_label()
	health_changed.emit(current_health, max_health)

	target_position = global_position

	setup_visuals()

	# 初始化两个固定行动拍槽，必须在第一次刷新规划显示之前完成。
	reset_planned_slots()

	enemy.right_clicked.connect(
		_on_enemy_right_clicked
	)

	update_plan_visuals()


func _process(_delta: float) -> void:
	update_skill_aim_preview()
	update_card_aim_preview()


# ---------- 初始化显示 ----------

func setup_visuals() -> void:
	move_range.polygon = create_circle_points(
		max_move_distance,
		circle_segments
	)
	move_range.color = Color(0.2, 0.65, 1.0, 0.18)
	move_range.z_index = -10
	move_range.visible = false

	attack_range.polygon = create_circle_points(
		attack_range_distance,
		circle_segments
	)
	attack_range.color = Color(1.0, 0.2, 0.2, 0.18)
	attack_range.z_index = -9
	attack_range.visible = false

	target_marker_1.polygon = create_circle_points(13.0, 32)
	target_marker_1.color = Color(1.0, 0.82, 0.15, 0.95)
	target_marker_1.z_index = 10
	target_marker_1.visible = false

	target_marker_2.polygon = create_circle_points(13.0, 32)
	target_marker_2.color = Color(1.0, 0.35, 0.1, 0.95)
	target_marker_2.z_index = 10
	target_marker_2.visible = false

	plan_line.width = 5.0
	plan_line.default_color = Color(1.0, 0.9, 0.35, 0.75)
	plan_line.z_index = -5
	plan_line.visible = false

	skill_aim_line.width = 4.0
	skill_aim_line.default_color = Color(0.35, 0.9, 1.0, 0.85)
	skill_aim_line.z_index = 5
	skill_aim_line.visible = false


# ---------- 输入 ----------

func _unhandled_input(event: InputEvent) -> void:
	if is_defeated:
		return

	if (
		is_instance_valid(battle_manager)
		and battle_manager.has_method("get_is_battle_ended")
		and battle_manager.get_is_battle_ended()
	):
		return

	if is_executing:
		return

	if event is InputEventMouseButton:
		if (
			event.button_index == MOUSE_BUTTON_RIGHT
			and event.pressed
		):
			match selected_action:
				ActionType.MOVE:
					plan_move_action(
						get_global_mouse_position()
					)

				ActionType.EZ_Q:
					plan_ez_q_action(
						get_global_mouse_position()
					)

			return

	if event is InputEventKey:
		if not event.pressed or event.echo:
			return

		match event.keycode:
			KEY_H:
				if enable_health_debug_keys:
					take_damage(6)

			KEY_J:
				if enable_health_debug_keys:
					heal(4)

			KEY_SPACE:
				request_start_round()

			KEY_BACKSPACE:
				undo_last_planned_action()

			KEY_ESCAPE:
				handle_escape_pressed()


# ---------- 选择卡牌 ----------


# 真正的CardView统一通过CardData进入现有战斗系统。
func select_card(card_data: CardData) -> void:
	if card_data == null:
		return

	if not can_select_card():
		return

	selected_card_data = card_data

	match card_data.effect_type:
		CardData.EffectType.MOVE:
			if card_data.move_distance > 0.0:
				max_move_distance = card_data.move_distance

			move_range.polygon = create_circle_points(
				max_move_distance,
				circle_segments
			)

			select_move_card()

		CardData.EffectType.LOCKED_ATTACK:
			if card_data.range_distance > 0.0:
				attack_range_distance = card_data.range_distance

			attack_range.polygon = create_circle_points(
				attack_range_distance,
				circle_segments
			)

			select_attack_card()

		CardData.EffectType.PROJECTILE:
			if card_data.range_distance > 0.0:
				ez_q_range = card_data.range_distance

			select_ez_q_card()

		_:
			status_message = (
				"尚未实现卡牌效果："
				+ card_data.display_name
			)
			emit_action_state()


func select_move_card() -> void:
	if not can_select_card():
		return

	if selected_action == ActionType.MOVE:
		selected_action = EMPTY_ACTION
		selected_card_data = null
		status_message = ""
	else:
		selected_action = ActionType.MOVE
		status_message = "请右键选择移动位置"

	update_plan_visuals()


func select_attack_card() -> void:
	if not can_select_card():
		return

	if selected_action == ActionType.ATTACK:
		selected_action = EMPTY_ACTION
		selected_card_data = null
		status_message = ""
	else:
		selected_action = ActionType.ATTACK
		status_message = "请右键锁定敌人"

	update_plan_visuals()


func select_ez_q_card() -> void:
	if not can_select_card():
		return

	if selected_action == ActionType.EZ_Q:
		selected_action = EMPTY_ACTION
		selected_card_data = null
		status_message = ""
	else:
		selected_action = ActionType.EZ_Q
		status_message = "请右键选择秘术射击方向"

	update_plan_visuals()


func reset_planned_slots() -> void:
	planned_actions.clear()
	planned_actions.append({})
	planned_actions.append({})

	planned_commands.clear()
	planned_commands.append(null)
	planned_commands.append(null)


func get_planned_action_count() -> int:
	var count: int = 0

	for action in planned_actions:
		if not action.is_empty():
			count += 1

	return count


func get_next_free_slot_index() -> int:
	for index in range(2):
		if planned_actions[index].is_empty():
			return index

	return -1


func get_last_planned_slot_index() -> int:
	for index in range(1, -1, -1):
		if not planned_actions[index].is_empty():
			return index

	return -1


func can_select_card() -> bool:
	if is_defeated or is_executing:
		return false

	if (
		is_instance_valid(battle_manager)
		and battle_manager.has_method("get_is_battle_ended")
		and battle_manager.get_is_battle_ended()
	):
		return false

	return get_planned_action_count() < 2


# ---------- CardCommand工具 ----------

func build_frozen_aim_state(
	origin: Vector2,
	target_point: Vector2,
	targeting_type: int,
	range_distance: float
) -> Dictionary:
	var offset: Vector2 = (
		target_point - origin
	)

	var direction_value: Vector2 = Vector2.RIGHT

	if offset.length() > 0.001:
		direction_value = offset.normalized()

	var actual_distance: float = offset.length()

	var safe_range: float = maxf(
		range_distance,
		0.001
	)

	var ratio: float = clampf(
		actual_distance / safe_range,
		0.0,
		1.0
	)

	return {
		"active": true,
		"targeting_type": targeting_type,
		"normalized_offset": direction_value * ratio,
		"direction": direction_value,
		"in_range": actual_distance <= range_distance,
		"range_distance": range_distance
	}


func create_base_command(
	slot_index: int,
	frozen_state: Dictionary
) -> CardCommand:
	if selected_card_data == null:
		return null

	var command := CardCommand.create(
		selected_card_data,
		self,
		slot_index
	)

	command.set_frozen_aim(
		frozen_state
	)

	return command


# ---------- 规划行动 ----------

func plan_move_action(clicked_position: Vector2) -> void:
	if selected_action != ActionType.MOVE:
		return

	var slot_index: int = get_next_free_slot_index()

	if slot_index < 0:
		return

	var planning_origin: Vector2 = (
		get_predicted_position_before_slot(
			slot_index
		)
	)

	var offset_to_click: Vector2 = (
		clicked_position - planning_origin
	)

	if offset_to_click.length() > max_move_distance:
		offset_to_click = (
			offset_to_click.normalized()
			* max_move_distance
		)

	var new_target: Vector2 = (
		planning_origin + offset_to_click
	)

	planned_actions[slot_index] = {
		"type": ActionType.MOVE,
		"target": new_target,
		"move_distance": max_move_distance
	}

	var frozen_state: Dictionary = build_frozen_aim_state(
		planning_origin,
		new_target,
		CardData.TargetingType.POSITION,
		max_move_distance
	)

	var command: CardCommand = create_base_command(
		slot_index,
		frozen_state
	)

	if command != null:
		command.set_position_target(new_target)
		command.commit()
		planned_commands[slot_index] = command

	selected_action = EMPTY_ACTION
	selected_card_data = null
	status_message = ""

	planned_action_committed.emit(
		slot_index,
		command
	)

	update_plan_visuals()


func _on_enemy_right_clicked(
	clicked_enemy: Area2D
) -> void:
	if is_executing:
		return

	if selected_action != ActionType.ATTACK:
		return

	plan_attack_action(clicked_enemy)


func plan_attack_action(
	attack_target: Area2D
) -> void:
	var slot_index: int = get_next_free_slot_index()

	if slot_index < 0:
		return

	if not is_instance_valid(attack_target):
		return

	planned_actions[slot_index] = {
		"type": ActionType.ATTACK,
		"target": attack_target
	}

	var planning_origin: Vector2 = (
		get_predicted_position_before_slot(
			slot_index
		)
	)

	var frozen_state: Dictionary = build_frozen_aim_state(
		planning_origin,
		attack_target.global_position,
		CardData.TargetingType.UNIT,
		attack_range_distance
	)

	var command: CardCommand = create_base_command(
		slot_index,
		frozen_state
	)

	if command != null:
		command.set_unit_target(attack_target)
		command.commit()
		planned_commands[slot_index] = command

	selected_action = EMPTY_ACTION
	selected_card_data = null
	status_message = ""

	planned_action_committed.emit(
		slot_index,
		command
	)

	update_plan_visuals()


func plan_ez_q_action(
	clicked_position: Vector2
) -> void:
	if selected_action != ActionType.EZ_Q:
		return

	var slot_index: int = get_next_free_slot_index()

	if slot_index < 0:
		return

	var predicted_origin: Vector2 = (
		get_predicted_position_before_slot(
			slot_index
		)
	)

	var aim_offset: Vector2 = (
		clicked_position - predicted_origin
	)

	if aim_offset.length() <= 0.001:
		status_message = "请选择一个明确的射击方向"
		emit_action_state()
		return

	var confirmed_direction: Vector2 = (
		aim_offset.normalized()
	)

	planned_actions[slot_index] = {
		"type": ActionType.EZ_Q,
		"direction": confirmed_direction
	}

	var frozen_state: Dictionary = build_frozen_aim_state(
		predicted_origin,
		clicked_position,
		CardData.TargetingType.DIRECTION,
		ez_q_range
	)

	var command: CardCommand = create_base_command(
		slot_index,
		frozen_state
	)

	if command != null:
		command.set_direction_target(
			confirmed_direction
		)
		command.commit()
		planned_commands[slot_index] = command

	selected_action = EMPTY_ACTION
	selected_card_data = null
	status_message = ""

	planned_action_committed.emit(
		slot_index,
		command
	)

	update_plan_visuals()


# ---------- 规划操作 ----------

func remove_planned_action_at(
	slot_index: int
) -> void:
	if is_executing:
		return

	if (
		slot_index < 0
		or slot_index >= 2
	):
		return

	if planned_actions[slot_index].is_empty():
		return

	planned_actions[slot_index] = {}

	if planned_commands[slot_index] != null:
		planned_commands[slot_index].cancel()

	planned_commands[slot_index] = null
	selected_action = EMPTY_ACTION
	selected_card_data = null
	status_message = ""

	planned_action_removed.emit(
		slot_index
	)

	update_plan_visuals()


func undo_last_planned_action() -> void:
	var slot_index: int = (
		get_last_planned_slot_index()
	)

	if slot_index < 0:
		return

	remove_planned_action_at(
		slot_index
	)


func clear_planned_actions() -> void:
	if is_executing:
		return

	if get_planned_action_count() == 0:
		return

	reset_planned_slots()
	selected_action = EMPTY_ACTION
	selected_card_data = null
	status_message = ""

	planned_actions_cleared.emit()
	update_plan_visuals()


func can_swap_planned_slots() -> bool:
	if is_executing:
		return false

	# 先构造交换后的两个槽。
	var test_slots: Array[Dictionary] = [
		planned_actions[1].duplicate(true),
		planned_actions[0].duplicate(true)
	]

	# 只验证移动牌是否仍然满足自己的移动距离。
	var simulated_position: Vector2 = global_position

	for action in test_slots:
		if action.is_empty():
			continue

		var action_type: int = int(
			action.get(
				"type",
				EMPTY_ACTION
			)
		)

		if action_type == ActionType.MOVE:
			var target: Vector2 = action.get(
				"target",
				simulated_position
			)

			var allowed_distance: float = float(
				action.get(
					"move_distance",
					max_move_distance
				)
			)

			if (
				simulated_position.distance_to(target)
				> allowed_distance + 0.01
			):
				return false

			simulated_position = target

	return true


func swap_planned_action_slots() -> void:
	if not can_swap_planned_slots():
		status_message = "交换失败：交换后有移动命令超出移动范围"
		emit_action_state()
		return

	var temporary: Dictionary = (
		planned_actions[0]
	)

	planned_actions[0] = planned_actions[1]
	planned_actions[1] = temporary

	var temporary_command: CardCommand = (
		planned_commands[0]
	)

	planned_commands[0] = planned_commands[1]
	planned_commands[1] = temporary_command

	if planned_commands[0] != null:
		planned_commands[0].slot_index = 0

	if planned_commands[1] != null:
		planned_commands[1].slot_index = 1

	selected_action = EMPTY_ACTION
	status_message = ""

	planned_slots_swapped.emit()
	update_plan_visuals()


func handle_escape_pressed() -> void:
	if selected_action != EMPTY_ACTION:
		selected_action = EMPTY_ACTION
		selected_card_data = null
		status_message = ""
		update_plan_visuals()
		return

	clear_planned_actions()


func request_start_round() -> void:
	if not is_instance_valid(battle_manager):
		return

	if battle_manager.has_method("start_round"):
		battle_manager.start_round()


func execute_planned_actions() -> void:
	request_start_round()


# BattleManager固定拿到两个槽。
# 空槽用空Dictionary表示，因此允许“只把牌放在第二行动拍”。
func consume_planned_actions() -> Array[Dictionary]:
	var copied_actions: Array[Dictionary] = []

	for index in range(2):
		copied_actions.append(
			planned_actions[index].duplicate(true)
		)

	reset_planned_slots()
	selected_action = EMPTY_ACTION
	status_message = ""
	hide_plan_visuals()
	emit_action_state()

	return copied_actions



# 新BattleManager从现在开始读取真正的CardCommand。
func consume_planned_commands() -> Array[CardCommand]:
	var copied_commands: Array[CardCommand] = []

	for index in range(2):
		copied_commands.append(
			planned_commands[index]
		)

	reset_planned_slots()
	selected_action = EMPTY_ACTION
	selected_card_data = null
	status_message = ""
	hide_plan_visuals()
	emit_action_state()

	return copied_commands


# ---------- BattleManager 控制的结算接口 ----------

func begin_resolution() -> void:
	if is_defeated:
		return

	is_executing = true
	selected_action = EMPTY_ACTION
	status_message = ""
	hide_plan_visuals()
	emit_action_state()


func end_resolution() -> void:
	is_executing = false
	is_moving = false
	velocity = Vector2.ZERO

	end_action_beat()

	if not is_defeated:
		update_plan_visuals()
	else:
		emit_action_state()


# ---------- 给CardEffectResolver调用的角色能力 ----------

# Player不再判断“这是移动牌还是Q牌”。
# Resolver已经完成解释，Player只接收“移动到这里”这种基础动作。
func begin_move_effect(
	move_target: Vector2
) -> void:
	target_position = move_target

	if (
		global_position.distance_to(
			target_position
		)
		<= stopping_distance
	):
		call_deferred(
			"notify_effect_finished"
		)
		return

	is_moving = true


# 锁定攻击也是一种角色基础能力：
# 在本行动拍持续观察一个目标。
func begin_locked_attack_effect(
	attack_target: Node2D,
	range_distance: float,
	damage_amount: int
) -> void:
	active_attack_target = attack_target
	active_attack_range_distance = maxf(
		range_distance,
		0.0
	)
	active_attack_damage = maxi(
		damage_amount,
		0
	)

	attack_triggered = false
	attack_window_open = true

	try_trigger_attack()


# Resolver中的弹体、等待、特殊动画结束后，
# 通过这个统一入口告诉BattleManager“该阻塞动作完成”。
func notify_effect_finished() -> void:
	_emit_action_finished()


func get_effect_stopping_distance() -> float:
	return stopping_distance


# BattleManager 在一拍中的移动和弹体都完成后调用。
func end_action_beat() -> void:
	attack_window_open = false
	active_attack_target = null
	attack_triggered = false
	active_attack_range_distance = 0.0
	active_attack_damage = 0


func try_trigger_attack() -> void:
	if not attack_window_open:
		return

	if attack_triggered:
		return

	if not is_instance_valid(active_attack_target):
		return

	var distance_to_target: float = (
		global_position.distance_to(
			active_attack_target.global_position
		)
	)

	if (
		distance_to_target
		<= active_attack_range_distance
	):
		attack_triggered = true

		if active_attack_target.has_method("take_damage"):
			active_attack_target.take_damage(
				active_attack_damage
			)


# ---------- 实际移动与攻击窗口检测 ----------

func _physics_process(delta: float) -> void:
	if attack_window_open and not attack_triggered:
		try_trigger_attack()

	if not is_moving:
		velocity = Vector2.ZERO
		return

	var direction_to_target: Vector2 = (
		target_position - global_position
	)

	var remaining_distance: float = (
		direction_to_target.length()
	)

	if remaining_distance <= stopping_distance:
		finish_current_movement()
		return

	velocity = (
		direction_to_target.normalized()
		* move_speed
	)

	if move_speed * delta > remaining_distance:
		velocity = direction_to_target / delta

	move_and_slide()


func finish_current_movement() -> void:
	global_position = target_position
	velocity = Vector2.ZERO
	is_moving = false
	_emit_action_finished()


func _emit_action_finished() -> void:
	action_finished.emit(self)


# ---------- 生命值与统一伤害 ----------

func take_damage(damage_amount: int) -> void:
	if is_defeated or damage_amount <= 0:
		return

	# 结算期间先交给 BattleManager 暂存，本拍结束再统一扣血。
	if (
		is_instance_valid(battle_manager)
		and battle_manager.has_method("get_is_resolving")
		and battle_manager.get_is_resolving()
	):
		battle_manager.queue_damage(
			self,
			damage_amount
		)
		return

	apply_damage_immediately(damage_amount)


func apply_damage_immediately(damage_amount: int) -> void:
	if is_defeated or damage_amount <= 0:
		return

	current_health = maxi(
		current_health - damage_amount,
		0
	)

	update_health_label()
	health_changed.emit(current_health, max_health)

	if current_health == 0:
		die()


func heal(heal_amount: int) -> void:
	if is_defeated or heal_amount <= 0:
		return

	current_health = mini(
		current_health + heal_amount,
		max_health
	)

	update_health_label()
	health_changed.emit(current_health, max_health)


func update_health_label() -> void:
	health_label.text = (
		"玩家 HP："
		+ str(current_health)
		+ " / "
		+ str(max_health)
	)


func die() -> void:
	if is_defeated:
		return

	is_defeated = true
	is_moving = false
	is_executing = false
	velocity = Vector2.ZERO

	end_action_beat()

	reset_planned_slots()
	selected_action = EMPTY_ACTION
	status_message = "玩家已倒下"

	hide_plan_visuals()
	modulate = Color(0.45, 0.45, 0.45, 0.65)

	died.emit()
	emit_action_state()


func get_current_health() -> int:
	return current_health


func get_max_health() -> int:
	return max_health


func get_is_defeated() -> bool:
	return is_defeated


# ---------- 规划显示 ----------

func get_predicted_position_before_slot(
	slot_index: int
) -> Vector2:
	var predicted_position: Vector2 = global_position

	for index in range(
		clampi(slot_index, 0, 2)
	):
		var action: Dictionary = (
			planned_actions[index]
		)

		if action.is_empty():
			continue

		var action_type: int = int(
			action.get(
				"type",
				EMPTY_ACTION
			)
		)

		if action_type == ActionType.MOVE:
			predicted_position = action.get(
				"target",
				predicted_position
			)

	return predicted_position


func get_predicted_position_after_plans() -> Vector2:
	return get_predicted_position_before_slot(2)


func get_current_planning_origin() -> Vector2:
	var slot_index: int = get_next_free_slot_index()

	if slot_index < 0:
		return get_predicted_position_after_plans()

	return get_predicted_position_before_slot(
		slot_index
	)


func update_plan_visuals() -> void:
	# 防御性保护：无论从编辑器热重载还是其他入口进来，
	# 都确保固定的两个行动拍槽已经存在。
	if planned_actions.size() < 2:
		reset_planned_slots()

	target_marker_1.visible = false
	target_marker_2.visible = false

	if not planned_actions[0].is_empty():
		var first_action: Dictionary = planned_actions[0]

		if int(
			first_action.get(
				"type",
				EMPTY_ACTION
			)
		) == ActionType.MOVE:
			target_marker_1.global_position = (
				first_action["target"]
			)
			target_marker_1.visible = true

	if not planned_actions[1].is_empty():
		var second_action: Dictionary = planned_actions[1]

		if int(
			second_action.get(
				"type",
				EMPTY_ACTION
			)
		) == ActionType.MOVE:
			target_marker_2.global_position = (
				second_action["target"]
			)
			target_marker_2.visible = true

	var line_points := PackedVector2Array()

	line_points.append(
		plan_line.to_local(global_position)
	)

	for index in range(2):
		var action: Dictionary = planned_actions[index]

		if action.is_empty():
			continue

		if int(
			action.get(
				"type",
				EMPTY_ACTION
			)
		) == ActionType.MOVE:
			line_points.append(
				plan_line.to_local(
					action["target"]
				)
			)

	plan_line.points = line_points
	plan_line.visible = line_points.size() > 1

	var planning_origin: Vector2 = (
		get_current_planning_origin()
	)

	if (
		selected_action == ActionType.MOVE
		and get_planned_action_count() < 2
	):
		move_range.global_position = planning_origin
		move_range.visible = true
	else:
		move_range.visible = false

	if (
		selected_action == ActionType.ATTACK
		and get_planned_action_count() < 2
	):
		attack_range.global_position = planning_origin
		attack_range.visible = true
	else:
		attack_range.visible = false

	emit_action_state()


func update_skill_aim_preview() -> void:
	if (
		is_executing
		or selected_action != ActionType.EZ_Q
		or get_planned_action_count() >= 2
	):
		skill_aim_line.visible = false
		return

	var predicted_origin: Vector2 = (
		get_current_planning_origin()
	)

	var mouse_offset: Vector2 = (
		get_global_mouse_position()
		- predicted_origin
	)

	var aim_direction: Vector2 = Vector2.RIGHT

	if mouse_offset.length() > 0.001:
		aim_direction = mouse_offset.normalized()

	var aim_end: Vector2 = (
		predicted_origin
		+ aim_direction * ez_q_range
	)

	skill_aim_line.points = PackedVector2Array(
		[
			skill_aim_line.to_local(
				predicted_origin
			),
			skill_aim_line.to_local(
				aim_end
			)
		]
	)

	skill_aim_line.visible = true


func update_card_aim_preview() -> void:
	if (
		is_defeated
		or is_executing
		or selected_action == EMPTY_ACTION
	):
		current_aim_state = {
			"active": false
		}

		aim_preview_changed.emit(
			current_aim_state
		)
		return

	var origin: Vector2 = (
		get_current_planning_origin()
	)

	var mouse_offset: Vector2 = (
		get_global_mouse_position()
		- origin
	)

	var direction: Vector2 = Vector2.RIGHT

	if mouse_offset.length() > 0.001:
		direction = mouse_offset.normalized()

	var targeting_type: int = (
		CardData.TargetingType.NONE
	)

	var range_distance: float = 1.0

	match selected_action:
		ActionType.MOVE:
			targeting_type = (
				CardData.TargetingType.POSITION
			)
			range_distance = max_move_distance

		ActionType.ATTACK:
			targeting_type = (
				CardData.TargetingType.UNIT
			)
			range_distance = attack_range_distance

		ActionType.EZ_Q:
			targeting_type = (
				CardData.TargetingType.DIRECTION
			)
			range_distance = ez_q_range

	var actual_distance: float = (
		mouse_offset.length()
	)

	var in_range: bool = (
		actual_distance <= range_distance
	)

	var distance_ratio: float = 0.0

	if range_distance > 0.001:
		distance_ratio = clampf(
			actual_distance / range_distance,
			0.0,
			1.0
		)

	var normalized_offset: Vector2 = (
		direction * distance_ratio
	)

	current_aim_state = {
		"active": true,
		"targeting_type": targeting_type,
		"normalized_offset": normalized_offset,
		"direction": direction,
		"in_range": in_range,
		"range_distance": range_distance
	}

	aim_preview_changed.emit(
		current_aim_state
	)


func hide_plan_visuals() -> void:
	move_range.visible = false
	attack_range.visible = false
	target_marker_1.visible = false
	target_marker_2.visible = false
	plan_line.visible = false
	skill_aim_line.visible = false


# ---------- 提供给 UI 的函数 ----------

func emit_action_state() -> void:
	action_state_changed.emit()


func get_planned_action_name(
	slot_index: int
) -> String:
	if (
		slot_index < 0
		or slot_index >= 2
	):
		return "空"

	if planned_actions[slot_index].is_empty():
		return "空"

	var action_type: int = int(
		planned_actions[slot_index].get(
			"type",
			EMPTY_ACTION
		)
	)

	match action_type:
		ActionType.MOVE:
			return "移动"

		ActionType.ATTACK:
			return "攻击"

		ActionType.EZ_Q:
			return "秘术射击"

	return "未知行动"


func get_planned_command(
	slot_index: int
) -> CardCommand:
	if (
		slot_index < 0
		or slot_index >= planned_commands.size()
	):
		return null

	return planned_commands[slot_index]


func get_selected_action_name() -> String:
	match selected_action:
		ActionType.MOVE:
			return "移动"

		ActionType.ATTACK:
			return "攻击"

		ActionType.EZ_Q:
			return "秘术射击"

	return ""


func get_status_message() -> String:
	return status_message


func get_is_executing() -> bool:
	return is_executing


# ---------- 工具函数 ----------

func create_circle_points(
	radius: float,
	segments: int
) -> PackedVector2Array:
	var points := PackedVector2Array()

	for index in range(segments):
		var angle: float = (
			TAU
			* float(index)
			/ float(segments)
		)

		var point := Vector2(
			cos(angle),
			sin(angle)
		) * radius

		points.append(point)

	return points

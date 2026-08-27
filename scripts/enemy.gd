extends Area2D


signal right_clicked(enemy: Area2D)
signal health_changed(current_health: int, max_health: int)
signal died
signal action_finished(actor: Node)


enum ActionType {
	WAIT,
	MOVE,
	ATTACK
}


const EMPTY_ACTION: int = -1


# ---------- 基础数值 ----------

@export var max_health: int = 20

@export var move_speed: float = 300.0
@export var stopping_distance: float = 4.0
@export var max_move_distance: float = 280.0

@export var attack_range_distance: float = 180.0
@export var attack_damage: int = 4

# AI移动时希望最终与玩家保持的大致距离。
@export var preferred_distance: float = 130.0


# ---------- 场景节点 ----------

@onready var battle_manager = $"../BattleManager"
@onready var health_label: Label = $HealthLabel
@onready var player: CharacterBody2D = $"../Player"


# ---------- 当前状态 ----------

var current_health: int = 0
var is_defeated: bool = false
var is_resolving: bool = false

var is_moving: bool = false
var move_target: Vector2

var attack_window_open: bool = false
var active_attack_target: Node2D = null
var attack_triggered: bool = false


func _ready() -> void:
	current_health = max_health
	move_target = global_position

	input_pickable = true

	update_health_label()
	health_changed.emit(current_health, max_health)


# ---------- 右键选中 ----------

func _input_event(
	viewport: Viewport,
	event: InputEvent,
	_shape_index: int
) -> void:
	if event is InputEventMouseButton:
		if (
			event.button_index == MOUSE_BUTTON_RIGHT
			and event.pressed
		):
			right_clicked.emit(self)
			viewport.set_input_as_handled()


# ---------- 敌人自动规划两张牌 ----------

func plan_round() -> Array[Dictionary]:
	var actions: Array[Dictionary] = []

	if is_defeated or not is_instance_valid(player):
		return actions

	var offset_to_player: Vector2 = (
		player.global_position - global_position
	)

	var current_distance: float = offset_to_player.length()

	# 第一张牌：如果距离较远，就朝玩家当前所在位置接近。
	if (
		current_distance > preferred_distance + stopping_distance
		and current_distance > 0.001
	):
		var travel_distance: float = minf(
			current_distance - preferred_distance,
			max_move_distance
		)

		var planned_target: Vector2 = (
			global_position
			+ offset_to_player.normalized()
			* travel_distance
		)

		actions.append(
			{
				"type": ActionType.MOVE,
				"target": planned_target
			}
		)
	else:
		actions.append(
			{
				"type": ActionType.WAIT
			}
		)

	# 第二张牌：无论现在多远，都提前锁定玩家。
	# 到第二拍时，只要玩家曾进入攻击范围，就会攻击一次。
	actions.append(
		{
			"type": ActionType.ATTACK,
			"target": player
		}
	)

	print(
		"敌人计划：",
		get_action_name(actions[0]),
		" → ",
		get_action_name(actions[1])
	)

	return actions


func get_action_name(action: Dictionary) -> String:
	var action_type: int = int(
		action.get("type", EMPTY_ACTION)
	)

	match action_type:
		ActionType.WAIT:
			return "等待"

		ActionType.MOVE:
			return "移动"

		ActionType.ATTACK:
			return "攻击"

	return "空"


# ---------- BattleManager 控制的结算接口 ----------

func begin_resolution() -> void:
	is_resolving = true


func end_resolution() -> void:
	is_resolving = false
	is_moving = false
	end_action_beat()


func is_action_blocking(action: Dictionary) -> bool:
	if is_defeated:
		return false

	var action_type: int = int(
		action.get("type", EMPTY_ACTION)
	)

	if action_type != ActionType.MOVE:
		return false

	var planned_target: Vector2 = action.get(
		"target",
		global_position
	)

	return (
		global_position.distance_to(planned_target)
		> stopping_distance
	)


func execute_managed_action(action: Dictionary) -> void:
	if is_defeated:
		return

	var action_type: int = int(
		action.get("type", EMPTY_ACTION)
	)

	match action_type:
		ActionType.WAIT:
			pass

		ActionType.MOVE:
			start_managed_move(action)

		ActionType.ATTACK:
			start_attack_window(action)


func start_managed_move(action: Dictionary) -> void:
	move_target = action.get(
		"target",
		global_position
	)

	if (
		global_position.distance_to(move_target)
		<= stopping_distance
	):
		call_deferred("_emit_action_finished")
		return

	is_moving = true


func start_attack_window(action: Dictionary) -> void:
	active_attack_target = action.get(
		"target",
		player
	)

	attack_triggered = false
	attack_window_open = true
	try_trigger_attack()


func end_action_beat() -> void:
	attack_window_open = false
	active_attack_target = null
	attack_triggered = false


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

	if distance_to_target <= attack_range_distance:
		attack_triggered = true

		if active_attack_target.has_method("take_damage"):
			active_attack_target.take_damage(
				attack_damage
			)


# ---------- 同步移动与攻击窗口 ----------

func _physics_process(delta: float) -> void:
	if attack_window_open and not attack_triggered:
		try_trigger_attack()

	if not is_moving:
		return

	var direction_to_target: Vector2 = (
		move_target - global_position
	)

	var remaining_distance: float = (
		direction_to_target.length()
	)

	if remaining_distance <= stopping_distance:
		finish_movement()
		return

	var frame_distance: float = move_speed * delta

	if frame_distance >= remaining_distance:
		global_position = move_target
		finish_movement()
		return

	global_position += (
		direction_to_target.normalized()
		* frame_distance
	)


func finish_movement() -> void:
	global_position = move_target
	is_moving = false
	_emit_action_finished()


func _emit_action_finished() -> void:
	action_finished.emit(self)


# ---------- 生命值与统一伤害 ----------

func take_damage(damage_amount: int) -> void:
	if is_defeated or damage_amount <= 0:
		return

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


func update_health_label() -> void:
	health_label.text = (
		"敌人 HP："
		+ str(current_health)
		+ " / "
		+ str(max_health)
	)


func die() -> void:
	if is_defeated:
		return

	is_defeated = true
	is_moving = false
	end_action_beat()

	died.emit()
	queue_free()


func get_is_defeated() -> bool:
	return is_defeated

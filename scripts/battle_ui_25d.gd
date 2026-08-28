class_name BattleUI25D
extends CanvasLayer


@export var player_path: NodePath = NodePath("../Player3D")
@export var enemy_path: NodePath = NodePath("../Enemy3D")
@export var targeting_controller_path: NodePath = NodePath(
	"../TargetingController3D"
)
@export var planning_controller_path: NodePath = NodePath(
	"../PlanningController3D"
)
@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")
@export var enemy_ai_controller_path: NodePath = NodePath(
	"../EnemyAIController3D"
)

@onready var hand_manager: HandManager = (
	$UIRoot/BottomBar/MainVBox/PlanningRow/HandContainer
)
@onready var action_slots_manager: ActionSlotsManager = (
	$UIRoot/BottomBar/MainVBox/PlanningRow/ActionSlotsArea
)
@onready var status_label: Label = (
	$UIRoot/BottomBar/MainVBox/InfoRow/StatusLabel
)
@onready var start_button: Button = (
	$UIRoot/BottomBar/MainVBox/InfoRow/StartButton
)
@onready var enemy_health_label: Label = (
	$UIRoot/BottomBar/MainVBox/InfoRow/EnemyHealthLabel
)
@onready var player_health_label: Label = (
	$UIRoot/BottomBar/MainVBox/InfoRow/PlayerHealthLabel
)
@onready var enemy_plan_label: Label = (
	$UIRoot/BottomBar/MainVBox/InfoRow/EnemyPlanLabel
)
@onready var bottom_bar: Control = $UIRoot/BottomBar
@onready var player_3d: Player25D = get_node(player_path)
@onready var enemy_3d: Enemy25D = get_node(enemy_path)
@onready var targeting_controller: TargetingController3D = get_node(
	targeting_controller_path
)
@onready var planning_controller: PlanningController3D = get_node(
	planning_controller_path
)
@onready var battle_manager: BattleManager25D = get_node(
	battle_manager_path
)
@onready var enemy_ai_controller: EnemyAIController3D = get_node(
	enemy_ai_controller_path
)


func _ready() -> void:
	player_3d.health_changed.connect(_on_player_health_changed)
	enemy_3d.health_changed.connect(_on_enemy_health_changed)
	enemy_ai_controller.plans_changed.connect(_on_enemy_plans_changed)
	hand_manager.card_selected.connect(_on_card_selected)
	targeting_controller.aim_state_changed.connect(
		_on_aim_state_changed
	)
	targeting_controller.targeting_cancelled.connect(
		_on_targeting_cancelled
	)
	planning_controller.command_planned.connect(_on_command_planned)
	planning_controller.command_removed.connect(_on_command_removed)
	planning_controller.planning_cleared.connect(_on_planning_cleared)
	battle_manager.battle_state_changed.connect(_on_battle_state_changed)
	battle_manager.round_rejected.connect(_on_round_rejected)
	action_slots_manager.pop_requested.connect(_on_pop_requested)
	action_slots_manager.internal_order_changed.connect(
		_on_internal_order_changed
	)
	start_button.pressed.connect(_on_start_button_pressed)
	_update_cards_enabled()
	_update_start_button()
	_set_idle_status()
	_on_enemy_health_changed(
		enemy_3d.get_current_health(),
		enemy_3d.max_health
	)
	_on_player_health_changed(
		player_3d.get_current_health(),
		player_3d.max_health
	)


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_RIGHT
		and event.pressed
		and not bottom_bar.get_global_rect().has_point(event.position)
	):
		_try_confirm_targeting(event.position)


func _on_card_selected(_card_data: CardData) -> void:
	if battle_manager.get_is_resolving():
		hand_manager.clear_selection()
		return

	var selected_card_data := hand_manager.get_selected_card_data()
	if selected_card_data == null:
		targeting_controller.cancel_targeting()
		_set_idle_status()
		return

	var next_beat_index := (
		planning_controller.get_next_available_basic_beat_index()
	)
	if next_beat_index < 0:
		hand_manager.clear_selection()
		return
	var planning_origin := planning_controller.get_predicted_origin_before_beat(
		next_beat_index,
		player_3d
	)
	targeting_controller.begin_targeting(
		selected_card_data,
		player_3d,
		planning_origin
	)
	status_label.text = "瞄准：%s｜再次点击或 Esc 取消" % (
		selected_card_data.display_name
	)


func _on_aim_state_changed(state: Dictionary) -> void:
	hand_manager.update_selected_aim_preview(state)


func _on_targeting_cancelled() -> void:
	hand_manager.clear_selection()
	_set_idle_status()


func _try_confirm_targeting(screen_position: Vector2) -> void:
	var card_data := hand_manager.get_selected_card_data()
	if (
		card_data == null
		or not targeting_controller.is_targeting()
		or not planning_controller.has_available_basic_beat()
	):
		return

	targeting_controller.refresh_targeting(screen_position)
	var command := planning_controller.confirm_targeting(
		card_data,
		player_3d,
		targeting_controller
	)
	if command != null:
		get_viewport().set_input_as_handled()


func _on_command_planned(
	beat_index: int,
	command: CardCommand
) -> void:
	action_slots_manager.commit_command(beat_index, command)
	hand_manager.clear_selection()
	targeting_controller.cancel_targeting()
	_update_cards_enabled()
	_update_start_button()
	status_label.text = "%s 已规划到行动拍 %d" % [
		command.get_display_name(),
		beat_index + 1
	]


func _on_pop_requested(beat_index: int) -> void:
	planning_controller.pop_command(beat_index)


func _on_command_removed(
	beat_index: int,
	_command: CardCommand
) -> void:
	action_slots_manager.apply_card_pop(beat_index, true)
	_update_cards_enabled()
	_update_start_button()
	status_label.text = "行动拍 %d 已清空，可重新规划" % (
		beat_index + 1
	)


func _on_internal_order_changed(beat_index: int) -> void:
	planning_controller.rotate_internal_order(beat_index)


func _on_planning_cleared() -> void:
	action_slots_manager.clear_all(false)
	_update_cards_enabled()
	_update_start_button()
	_set_idle_status()


func clear_planning() -> void:
	if battle_manager.get_is_resolving():
		return
	planning_controller.clear_planning()


func _on_start_button_pressed() -> void:
	if battle_manager.get_is_resolving():
		return
	targeting_controller.cancel_targeting()
	enemy_ai_controller.plan_round()
	battle_manager.start_round()
	_update_start_button()


func _on_battle_state_changed() -> void:
	var resolving := battle_manager.get_is_resolving()
	var battle_ended := battle_manager.get_is_battle_ended()
	targeting_controller.set_targeting_enabled(
		not resolving and not battle_ended
	)
	hand_manager.set_cards_enabled(
		not resolving
		and not battle_ended
		and planning_controller.has_available_basic_beat()
	)
	action_slots_manager.set_interaction_enabled(
		not resolving and not battle_ended
	)
	_update_start_button()
	status_label.text = battle_manager.get_phase_text()


func _on_round_rejected(reason: String) -> void:
	status_label.text = reason
	_update_start_button()


func _on_enemy_health_changed(current: int, maximum: int) -> void:
	enemy_health_label.text = "敌人 HP: %d / %d" % [current, maximum]


func _on_player_health_changed(current: int, maximum: int) -> void:
	player_health_label.text = "玩家 HP: %d / %d" % [current, maximum]


func _on_enemy_plans_changed() -> void:
	enemy_plan_label.text = enemy_ai_controller.get_plan_summary()


func _update_cards_enabled() -> void:
	hand_manager.set_cards_enabled(
		not battle_manager.get_is_resolving()
		and not battle_manager.get_is_battle_ended()
		and planning_controller.has_available_basic_beat()
	)


func _update_start_button() -> void:
	start_button.disabled = (
		battle_manager.get_is_resolving()
		or battle_manager.get_is_battle_ended()
		or planning_controller.get_planned_command_count() == 0
	)


func _set_idle_status() -> void:
	status_label.text = "点击卡牌开始 3D 瞄准"

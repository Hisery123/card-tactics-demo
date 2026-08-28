class_name BattleUI25D
extends CanvasLayer


@export var player_path: NodePath = NodePath("../Player3D")
@export var targeting_controller_path: NodePath = NodePath(
	"../TargetingController3D"
)
@export var planning_controller_path: NodePath = NodePath(
	"../PlanningController3D"
)

@onready var hand_manager: HandManager = (
	$UIRoot/BottomBar/MainVBox/PlanningRow/HandContainer
)
@onready var action_slots_manager: ActionSlotsManager = (
	$UIRoot/BottomBar/MainVBox/PlanningRow/ActionSlotsArea
)
@onready var status_label: Label = (
	$UIRoot/BottomBar/MainVBox/StatusLabel
)
@onready var bottom_bar: Control = $UIRoot/BottomBar
@onready var player_3d: Node3D = get_node(player_path)
@onready var targeting_controller: TargetingController3D = get_node(
	targeting_controller_path
)
@onready var planning_controller: PlanningController3D = get_node(
	planning_controller_path
)


func _ready() -> void:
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
	action_slots_manager.pop_requested.connect(_on_pop_requested)
	action_slots_manager.internal_order_changed.connect(
		_on_internal_order_changed
	)
	_update_cards_enabled()
	_set_idle_status()


func _unhandled_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_RIGHT
		and event.pressed
		and not bottom_bar.get_global_rect().has_point(event.position)
	):
		_try_confirm_targeting(event.position)


func _on_card_selected(_card_data: CardData) -> void:
	var selected_card_data := hand_manager.get_selected_card_data()
	if selected_card_data == null:
		targeting_controller.cancel_targeting()
		_set_idle_status()
		return

	targeting_controller.begin_targeting(
		selected_card_data,
		player_3d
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
	status_label.text = "行动拍 %d 已清空，可重新规划" % (
		beat_index + 1
	)


func _on_internal_order_changed(beat_index: int) -> void:
	planning_controller.rotate_internal_order(beat_index)


func _on_planning_cleared() -> void:
	action_slots_manager.clear_all(false)
	_update_cards_enabled()
	_set_idle_status()


func clear_planning() -> void:
	planning_controller.clear_planning()


func _update_cards_enabled() -> void:
	hand_manager.set_cards_enabled(
		planning_controller.has_available_basic_beat()
	)


func _set_idle_status() -> void:
	status_label.text = "点击卡牌开始 3D 瞄准"

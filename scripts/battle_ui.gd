extends CanvasLayer


@onready var player = $"../Player"
@onready var battle_manager = $"../BattleManager"


# ---------- 布局 ----------

@onready var ui_root: Control = $UIRoot

@onready var bottom_bar: PanelContainer = (
	$UIRoot/BottomBar
)

@onready var main_vbox: VBoxContainer = (
	$UIRoot/BottomBar/MainVBox
)

@onready var top_row: HBoxContainer = (
	$UIRoot/BottomBar/MainVBox/TopRow
)

@onready var hand_manager: HandManager = (
	$UIRoot/BottomBar/MainVBox/TopRow/HandContainer
)

@onready var action_slots_manager: ActionSlotsManager = (
	$UIRoot/BottomBar/MainVBox/TopRow/ActionSlotsArea
)

@onready var action_row: HBoxContainer = (
	$UIRoot/BottomBar/MainVBox/ActionRow
)


# ---------- 状态文字 ----------

@onready var phase_label: Label = (
	$UIRoot/BottomBar/MainVBox/ActionRow/PhaseLabel
)

@onready var slot_1_label: Label = (
	$UIRoot/BottomBar/MainVBox/ActionRow/Slot1Label
)

@onready var slot_2_label: Label = (
	$UIRoot/BottomBar/MainVBox/ActionRow/Slot2Label
)


# ---------- 操作按钮 ----------

@onready var execute_button: Button = (
	$UIRoot/BottomBar/MainVBox/ActionRow/ExecuteButton
)

@onready var undo_button: Button = (
	$UIRoot/BottomBar/MainVBox/ActionRow/UndoButton
)

@onready var clear_button: Button = (
	$UIRoot/BottomBar/MainVBox/ActionRow/ClearButton
)



var was_resolving: bool = false


func _ready() -> void:
	setup_ui_layout()

	player.action_state_changed.connect(
		_on_state_changed
	)

	player.aim_preview_changed.connect(
		_on_aim_preview_changed
	)

	player.planned_action_committed.connect(
		_on_planned_action_committed
	)

	player.planned_action_removed.connect(
		_on_planned_action_removed
	)

	player.planned_actions_cleared.connect(
		_on_planned_actions_cleared
	)

	battle_manager.battle_state_changed.connect(
		_on_state_changed
	)

	hand_manager.card_selected.connect(
		_on_hand_card_selected
	)

	action_slots_manager.pop_requested.connect(
		_on_slot_pop_requested
	)

	execute_button.pressed.connect(
		_on_execute_button_pressed
	)

	undo_button.pressed.connect(
		_on_undo_button_pressed
	)

	clear_button.pressed.connect(
		_on_clear_button_pressed
	)

	refresh_interface()


# ---------- UI布局 ----------

func setup_ui_layout() -> void:
	layer = 10

	ui_root.modulate = Color.WHITE
	ui_root.self_modulate = Color.WHITE
	bottom_bar.modulate = Color.WHITE
	main_vbox.modulate = Color.WHITE
	top_row.modulate = Color.WHITE
	hand_manager.modulate = Color.WHITE
	action_slots_manager.modulate = Color.WHITE
	action_row.modulate = Color.WHITE

	ui_root.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	ui_root.mouse_filter = (
		Control.MOUSE_FILTER_IGNORE
	)

	bottom_bar.set_anchors_preset(
		Control.PRESET_BOTTOM_WIDE
	)

	bottom_bar.offset_left = 20.0
	bottom_bar.offset_right = -20.0

	# 现在手牌和两个行动拍处于同一横排，
	# 不再上下叠加占据大半个战场。
	bottom_bar.offset_top = -330.0
	bottom_bar.offset_bottom = -20.0

	# 左边手牌吃掉剩余宽度；
	# 两个行动拍固定在这一行的右侧。
	hand_manager.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL
	)

	action_slots_manager.size_flags_horizontal = (
		Control.SIZE_SHRINK_END
	)

	top_row.custom_minimum_size.y = 240.0

	ui_root.visible = true
	bottom_bar.visible = true
	main_vbox.visible = true
	top_row.visible = true
	hand_manager.visible = true
	action_slots_manager.visible = true
	action_row.visible = true

	slot_1_label.visible = false
	slot_2_label.visible = false


# ---------- 手牌与瞄准 ----------

func _on_hand_card_selected(
	card_data: CardData
) -> void:
	player.select_card(card_data)


func _on_aim_preview_changed(
	state: Dictionary
) -> void:
	hand_manager.update_selected_aim_preview(
		state
	)


func _on_planned_action_committed(
	slot_index: int,
	command: CardCommand
) -> void:
	if command != null:
		action_slots_manager.commit_command(
			slot_index,
			command
		)

	hand_manager.clear_selection()


# ---------- 盖牌槽 ----------

# 现在左键不再交换行动拍1与行动拍2。
# 左键换序已经完全封装在ActionSlot内部，
# 并且只有同一行动拍里至少有2张牌才会生效。

func _on_slot_pop_requested(
	slot_index: int
) -> void:
	player.remove_planned_action_at(
		slot_index
	)


func _on_planned_action_removed(
	slot_index: int
) -> void:
	action_slots_manager.apply_card_pop(
		slot_index,
		true
	)


func _on_planned_actions_cleared() -> void:
	action_slots_manager.clear_all(
		true
	)


# ---------- 战斗操作 ----------

func _on_execute_button_pressed() -> void:
	battle_manager.start_round()


func _on_undo_button_pressed() -> void:
	player.undo_last_planned_action()


func _on_clear_button_pressed() -> void:
	player.clear_planned_actions()


func _on_state_changed(
	_unused = null
) -> void:
	refresh_interface()


# ---------- 界面刷新 ----------

func refresh_interface() -> void:
	var planned_count: int = (
		player.get_planned_action_count()
	)

	var executing: bool = (
		battle_manager.get_is_resolving()
	)

	var battle_ended: bool = (
		battle_manager.get_is_battle_ended()
	)

	var selected_action_name: String = (
		player.get_selected_action_name()
	)

	var status_message: String = (
		player.get_status_message()
	)

	if selected_action_name.is_empty():
		hand_manager.clear_selection()

	if executing or battle_ended:
		phase_label.text = (
			battle_manager.get_phase_text()
		)

	elif not status_message.is_empty():
		phase_label.text = (
			"阶段：规划｜"
			+ status_message
		)

	elif not selected_action_name.is_empty():
		phase_label.text = (
			"阶段：规划｜已选择："
			+ selected_action_name
		)

	else:
		phase_label.text = "阶段：规划"

	var cards_enabled: bool = (
		not executing
		and not battle_ended
		and planned_count < 2
	)

	hand_manager.set_cards_enabled(
		cards_enabled
	)

	action_slots_manager.set_interaction_enabled(
		not executing
		and not battle_ended
	)

	execute_button.disabled = (
		executing
		or battle_ended
		or planned_count == 0
	)

	undo_button.disabled = (
		executing
		or battle_ended
		or planned_count == 0
	)

	clear_button.disabled = (
		executing
		or battle_ended
		or planned_count == 0
	)

	if was_resolving and not executing:
		action_slots_manager.clear_all(
			false
		)

	was_resolving = executing

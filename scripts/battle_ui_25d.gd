class_name BattleUI25D
extends CanvasLayer

signal selected_combatant_changed(combatant: Node3D)
## Emitted when the player dismisses the victory / defeat screen.
signal result_acknowledged(player_victory: bool)

const ENEMY_ENTRY_SCENE: PackedScene = preload("res://scenes/ui/battle/enemy_intent_entry.tscn")
const HINT_IDLE := "点击卡牌进行规划　·　右键行动槽撤回"
const HINT_TARGETING := "右键确认目标　·　Esc 取消"
const HINT_RESOLVING := "行动结算中……"

const MOVE_CARD: CardData = preload("res://cards/basic_move.tres")
const ATTACK_CARD: CardData = preload("res://cards/basic_attack.tres")
const MYSTIC_SHOT_CARD: CardData = preload("res://cards/ez_q.tres")
const VOLLEY_CARD: CardData = preload("res://cards/volley.tres")
const FLASH_CARD: CardData = preload("res://cards/flash.tres")
const COCOON_CARD: CardData = preload("res://cards/cocoon.tres")

@export var player_paths: Array[NodePath] = []
@export var planning_controller_paths: Array[NodePath] = []
@export var hero_1_cards: Array[CardData] = []
@export var hero_2_cards: Array[CardData] = []
@export var targeting_controller_path: NodePath = NodePath("../TargetingController3D")
@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")
@export var ghost_manager_path: NodePath = NodePath("../PredictionGhostManager3D")
@export var world_unit_interaction_path: NodePath = NodePath("../WorldUnitInteraction3D")
@export var show_debug_hero_buttons: bool = false

@onready var hand_manager: HandManager = %HandContainer
@onready var action_slots_manager: ActionSlotsManager = %ActionSlotsArea
@onready var status_label: Label = %StatusLabel
@onready var start_button: Button = %StartButton
@onready var hero_1_button: Button = %Hero1Button
@onready var hero_2_button: Button = %Hero2Button
@onready var bottom_bar: Control = %BottomBar
@onready var phase_label: Label = %PhaseLabel
@onready var round_label: Label = %RoundLabel
@onready var hint_label: Label = %HintLabel
@onready var plan_hint_label: Label = %PlanHintLabel
@onready var enemy_panel: VBoxContainer = %EnemyPanel
@onready var feedback_layer: BattleFeedbackLayer = %FeedbackLayer
@onready var result_overlay: BattleResultOverlay = %ResultOverlay
@onready var battle_tutorial: TutorialHint = %BattleTutorial
@onready var targeting_controller: TargetingController3D = get_node(targeting_controller_path)
@onready var battle_manager: BattleManager25D = get_node(battle_manager_path)
@onready var ghost_manager: PredictionGhostManager3D = get_node(ghost_manager_path)

var players: Array[Player25D] = []
var planning_controllers: Array[PlanningController3D] = []
var selected_hero_index: int = 0
var player_3d: Player25D
var planning_controller: PlanningController3D
## Extra line shown on the victory screen (e.g. loot); set by the encounter flow.
var result_detail_text: String = ""
var round_number: int = 1
var _was_resolving: bool = false
var _result_shown: bool = false
var _status_tween: Tween


func _ready() -> void:
	if hero_1_cards.is_empty():
		hero_1_cards = [MOVE_CARD, ATTACK_CARD, MYSTIC_SHOT_CARD, VOLLEY_CARD, FLASH_CARD]
	if hero_2_cards.is_empty():
		hero_2_cards = [MOVE_CARD, ATTACK_CARD, COCOON_CARD, FLASH_CARD, VOLLEY_CARD]
	for path in player_paths:
		var player := get_node(path) as Player25D
		if player != null:
			players.append(player)
	for path in planning_controller_paths:
		var controller := get_node(path) as PlanningController3D
		if controller != null:
			planning_controllers.append(controller)
			controller.command_planned.connect(_on_command_planned.bind(controller))
			controller.command_removed.connect(_on_command_removed.bind(controller))
			controller.planning_cleared.connect(_on_planning_cleared.bind(controller))
			controller.plan_validity_changed.connect(_on_plan_validity_changed)
	_build_enemy_panel()
	feedback_layer.bind_combatants(battle_manager.player_combatants)
	feedback_layer.bind_combatants(battle_manager.enemy_combatants)
	result_overlay.acknowledged.connect(_on_result_acknowledged)
	visibility_changed.connect(_on_visibility_changed)

	hand_manager.card_selected.connect(_on_card_selected)
	targeting_controller.aim_state_changed.connect(_on_aim_state_changed)
	targeting_controller.targeting_cancelled.connect(_on_targeting_cancelled)
	battle_manager.battle_state_changed.connect(_on_battle_state_changed)
	battle_manager.round_rejected.connect(_on_round_rejected)
	action_slots_manager.pop_requested.connect(_on_pop_requested)
	start_button.pressed.connect(_on_start_button_pressed)
	hero_1_button.pressed.connect(_select_hero.bind(0))
	hero_2_button.pressed.connect(_select_hero.bind(1))
	hero_1_button.visible = show_debug_hero_buttons
	hero_2_button.visible = show_debug_hero_buttons
	_select_hero(0)
	_refresh_phase_display()
	_on_visibility_changed()


func _select_hero(index: int) -> void:
	if battle_manager.get_is_resolving() or targeting_controller.is_targeting():
		return
	if index < 0 or index >= mini(players.size(), planning_controllers.size()):
		return
	selected_hero_index = index
	player_3d = players[index]
	planning_controller = planning_controllers[index]
	var cards := hero_1_cards if index == 0 else hero_2_cards
	hand_manager.set_starting_cards(cards)
	_rebuild_action_slot()
	ghost_manager.bind_sources(player_3d, planning_controller)
	var world_interaction := get_node_or_null(world_unit_interaction_path) as WorldUnitInteraction3D
	if world_interaction != null:
		world_interaction.set_selected_combatant(player_3d)
	hero_1_button.disabled = index == 0
	hero_2_button.disabled = index == 1
	_set_status("")
	_update_cards_enabled()
	_update_start_button()
	selected_combatant_changed.emit(player_3d)


func set_selected_human_combatant(combatant: Node3D) -> void:
	if targeting_controller.is_targeting():
		return
	var index := players.find(combatant)
	if index >= 0:
		_select_hero(index)


func get_selected_human_combatant() -> Node3D:
	return player_3d


func get_selected_planning_controller() -> PlanningController3D:
	return planning_controller


func _rebuild_action_slot() -> void:
	action_slots_manager.clear_all(false)
	if planning_controller == null:
		return
	for command in planning_controller.get_beat_commands(0):
		action_slots_manager.commit_command(0, command)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not bottom_bar.get_global_rect().has_point(event.position):
		_try_confirm_targeting(event.position)


func _on_card_selected(_card_data: CardData) -> void:
	if battle_manager.get_is_resolving() or not _is_alive(player_3d):
		hand_manager.clear_selection()
		return
	var card_data := hand_manager.get_selected_card_data()
	if card_data == null:
		targeting_controller.cancel_targeting()
		return
	var rejection := planning_controller.get_planning_rejection_reason(card_data)
	if not rejection.is_empty():
		hand_manager.clear_selection()
		targeting_controller.cancel_targeting()
		_set_status(rejection, true)
		return
	var command_index := planning_controller.get_beat_plan(0).get_command_count()
	var origin := planning_controller.get_predicted_origin_before_command(0, command_index, player_3d)
	targeting_controller.begin_targeting(card_data, player_3d, origin)
	_set_status("%s　瞄准：%s" % [player_3d.combatant_label, card_data.display_name])
	hint_label.text = HINT_TARGETING


func _try_confirm_targeting(screen_position: Vector2) -> void:
	var card_data := hand_manager.get_selected_card_data()
	if card_data == null or not targeting_controller.is_targeting() or not planning_controller.can_plan_card(card_data):
		return
	targeting_controller.refresh_targeting(screen_position)
	var command := planning_controller.confirm_targeting(card_data, player_3d, targeting_controller)
	if command != null:
		get_viewport().set_input_as_handled()


func _on_aim_state_changed(state: Dictionary) -> void:
	hand_manager.update_selected_aim_preview(state)


func _on_targeting_cancelled() -> void:
	hand_manager.clear_selection()
	if not battle_manager.get_is_resolving():
		hint_label.text = HINT_IDLE
		_set_status("")


func _on_command_planned(beat_index: int, command: CardCommand, source: PlanningController3D) -> void:
	if source == planning_controller:
		AudioManager.play_sfx(&"card_place")
		action_slots_manager.commit_command(beat_index, command)
		hand_manager.clear_selection()
		targeting_controller.cancel_targeting()
	_refresh_world_plan_highlights()
	_update_start_button()


func _on_pop_requested(beat_index: int) -> void:
	if planning_controller != null:
		planning_controller.pop_command(beat_index)


func _on_command_removed(beat_index: int, _command: CardCommand, source: PlanningController3D) -> void:
	if source == planning_controller:
		AudioManager.play_sfx(&"card_cancel")
		action_slots_manager.apply_card_pop(beat_index, true)
	_refresh_world_plan_highlights()
	_update_start_button()


func _on_planning_cleared(source: PlanningController3D) -> void:
	if source == planning_controller:
		action_slots_manager.clear_all(false)
	_refresh_world_plan_highlights()
	_update_start_button()


func _on_plan_validity_changed(_valid: bool, _reason: String) -> void:
	_update_start_button()


func _on_start_button_pressed() -> void:
	targeting_controller.cancel_targeting()
	battle_manager.start_round()
	_update_start_button()


func _on_battle_state_changed() -> void:
	var enabled := not battle_manager.get_is_resolving() and not battle_manager.get_is_battle_ended()
	targeting_controller.set_targeting_enabled(enabled)
	action_slots_manager.set_interaction_enabled(enabled)
	hero_1_button.disabled = not enabled or selected_hero_index == 0 or not _is_alive(players[0])
	hero_2_button.disabled = not enabled or selected_hero_index == 1 or players.size() < 2 or not _is_alive(players[1])
	_update_cards_enabled()
	_update_start_button()
	_refresh_phase_display()


func _on_round_rejected(reason: String) -> void:
	AudioManager.play_sfx(&"ui_deny")
	_set_status(reason, true)
	_update_start_button()


func _update_cards_enabled() -> void:
	hand_manager.set_cards_enabled(not battle_manager.get_is_resolving() and not battle_manager.get_is_battle_ended() and _is_alive(player_3d))


func _update_start_button() -> void:
	var busy := battle_manager.get_is_resolving() or battle_manager.get_is_battle_ended()
	var invalid_reason := battle_manager.get_player_plans_invalid_reason()
	start_button.disabled = busy or not invalid_reason.is_empty()
	plan_hint_label.text = "" if busy else invalid_reason


func _is_alive(combatant: Node) -> bool:
	return is_instance_valid(combatant) and combatant.has_method("is_alive") and bool(combatant.call("is_alive"))


func _refresh_world_plan_highlights() -> void:
	var world_interaction := get_node_or_null(world_unit_interaction_path) as WorldUnitInteraction3D
	if world_interaction != null:
		world_interaction.refresh_locked_targets()


# ---------- 表现层：阶段提示、敌方面板、结算界面 ----------

func _build_enemy_panel() -> void:
	for child in enemy_panel.get_children():
		if child is EnemyIntentEntry:
			child.queue_free()
	for enemy in battle_manager.enemy_combatants:
		var controller: EnemyAIController3D = null
		for ai in battle_manager.enemy_ai_controllers:
			if ai.enemy == enemy:
				controller = ai
				break
		var entry := ENEMY_ENTRY_SCENE.instantiate() as EnemyIntentEntry
		enemy_panel.add_child(entry)
		entry.bind(enemy, controller)


func _refresh_phase_display() -> void:
	var resolving := battle_manager.get_is_resolving()
	if battle_manager.get_is_battle_ended():
		phase_label.text = "战斗结束"
		hint_label.text = ""
		_set_status("")
		_show_result()
	elif resolving:
		phase_label.text = "行动结算"
		hint_label.text = HINT_RESOLVING
		if not _was_resolving:
			_set_status("")
			feedback_layer.announce("行动结算", "双方同时行动", 0.6)
	else:
		phase_label.text = "规划阶段"
		hint_label.text = HINT_IDLE
		if _was_resolving:
			round_number += 1
			feedback_layer.announce("第 %d 回合" % round_number, "规划你的行动", 0.7)
	round_label.text = "第 %d 回合" % round_number
	_was_resolving = resolving


func _set_status(message: String, warning: bool = false) -> void:
	status_label.text = message
	status_label.add_theme_color_override(&"font_color", UIPalette.DANGER if warning else UIPalette.PARCHMENT)
	if _status_tween != null and _status_tween.is_valid():
		_status_tween.kill()
	status_label.modulate.a = 1.0
	if warning and not message.is_empty():
		var origin_x := status_label.position.x
		_status_tween = create_tween()
		for offset: float in [8.0, -8.0, 5.0, -5.0, 0.0]:
			_status_tween.tween_property(status_label, "position:x", origin_x + offset, 0.04)
		_status_tween.tween_interval(2.2)
		_status_tween.tween_property(status_label, "modulate:a", 0.0, 0.5)


func _on_visibility_changed() -> void:
	if visible:
		call_deferred(&"_announce_battle_start")


func _announce_battle_start() -> void:
	if not visible or not can_process() or battle_manager.get_is_battle_ended():
		return
	round_number = 1
	_was_resolving = false
	_result_shown = false
	_refresh_phase_display()
	feedback_layer.announce("战斗开始", "第 1 回合　·　规划你的行动", 1.0)
	battle_tutorial.show_once()


func _show_result() -> void:
	if _result_shown:
		return
	_result_shown = true
	var players_alive := false
	for combatant in battle_manager.player_combatants:
		if _is_alive(combatant):
			players_alive = true
			break
	var enemies_alive := false
	for combatant in battle_manager.enemy_combatants:
		if _is_alive(combatant):
			enemies_alive = true
			break
	var is_draw := not players_alive and not enemies_alive
	await get_tree().create_timer(0.8).timeout
	result_overlay.show_result(players_alive, is_draw, result_detail_text if players_alive else "")


func _on_result_acknowledged() -> void:
	var player_victory := false
	for combatant in battle_manager.player_combatants:
		if _is_alive(combatant):
			player_victory = true
			break
	result_acknowledged.emit(player_victory)

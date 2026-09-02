class_name BattleUI25D
extends CanvasLayer

signal selected_combatant_changed(combatant: Node3D)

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

@onready var hand_manager: HandManager = $UIRoot/BottomBar/MainVBox/PlanningRow/HandContainer
@onready var action_slots_manager: ActionSlotsManager = $UIRoot/BottomBar/MainVBox/PlanningRow/ActionSlotsArea
@onready var status_label: Label = $UIRoot/BottomBar/MainVBox/InfoRow/StatusLabel
@onready var start_button: Button = $UIRoot/BottomBar/MainVBox/InfoRow/StartButton
@onready var enemy_health_label: Label = $UIRoot/BottomBar/MainVBox/InfoRow/EnemyHealthLabel
@onready var player_health_label: Label = $UIRoot/BottomBar/MainVBox/InfoRow/PlayerHealthLabel
@onready var enemy_plan_label: Label = $UIRoot/BottomBar/MainVBox/InfoRow/EnemyPlanLabel
@onready var hero_1_button: Button = $UIRoot/BottomBar/MainVBox/InfoRow/Hero1Button
@onready var hero_2_button: Button = $UIRoot/BottomBar/MainVBox/InfoRow/Hero2Button
@onready var bottom_bar: Control = $UIRoot/BottomBar
@onready var targeting_controller: TargetingController3D = get_node(targeting_controller_path)
@onready var battle_manager: BattleManager25D = get_node(battle_manager_path)
@onready var ghost_manager: PredictionGhostManager3D = get_node(ghost_manager_path)

var players: Array[Player25D] = []
var planning_controllers: Array[PlanningController3D] = []
var selected_hero_index: int = 0
var player_3d: Player25D
var planning_controller: PlanningController3D


func _ready() -> void:
	if hero_1_cards.is_empty():
		hero_1_cards = [MOVE_CARD, ATTACK_CARD, MYSTIC_SHOT_CARD, VOLLEY_CARD, FLASH_CARD]
	if hero_2_cards.is_empty():
		hero_2_cards = [MOVE_CARD, ATTACK_CARD, COCOON_CARD, FLASH_CARD, VOLLEY_CARD]
	for path in player_paths:
		var player := get_node(path) as Player25D
		if player != null:
			players.append(player)
			player.health_changed.connect(_on_any_health_changed)
	for path in planning_controller_paths:
		var controller := get_node(path) as PlanningController3D
		if controller != null:
			planning_controllers.append(controller)
			controller.command_planned.connect(_on_command_planned.bind(controller))
			controller.command_removed.connect(_on_command_removed.bind(controller))
			controller.planning_cleared.connect(_on_planning_cleared.bind(controller))
			controller.plan_validity_changed.connect(_on_plan_validity_changed)
	for enemy in battle_manager.enemy_combatants:
		enemy.health_changed.connect(_on_any_health_changed)
	for ai in battle_manager.enemy_ai_controllers:
		ai.plans_changed.connect(_update_enemy_plan_label)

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
	_update_health_labels()
	_update_enemy_plan_label()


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
	status_label.text = "当前：%s" % player_3d.combatant_label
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
		status_label.text = rejection
		return
	var command_index := planning_controller.get_beat_plan(0).get_command_count()
	var origin := planning_controller.get_predicted_origin_before_command(0, command_index, player_3d)
	targeting_controller.begin_targeting(card_data, player_3d, origin)
	status_label.text = "%s 瞄准：%s" % [player_3d.combatant_label, card_data.display_name]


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


func _on_command_planned(beat_index: int, command: CardCommand, source: PlanningController3D) -> void:
	if source == planning_controller:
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
	_update_health_labels()
	status_label.text = battle_manager.get_phase_text()


func _on_round_rejected(reason: String) -> void:
	status_label.text = reason
	_update_start_button()


func _update_cards_enabled() -> void:
	hand_manager.set_cards_enabled(not battle_manager.get_is_resolving() and not battle_manager.get_is_battle_ended() and _is_alive(player_3d))


func _update_start_button() -> void:
	start_button.disabled = battle_manager.get_is_resolving() or battle_manager.get_is_battle_ended() or not battle_manager.are_player_plans_valid()


func _on_any_health_changed(_current: int, _maximum: int) -> void:
	_update_health_labels()


func _update_health_labels() -> void:
	var player_parts: PackedStringArray = []
	for combatant in players:
		player_parts.append("%s %d/%d" % [combatant.combatant_label, combatant.get_current_hp(), combatant.max_health])
	player_health_label.text = " | ".join(player_parts)
	var enemy_parts: PackedStringArray = []
	for combatant in battle_manager.enemy_combatants:
		enemy_parts.append("%s %d/%d" % [combatant.combatant_label, combatant.get_current_hp(), combatant.max_health])
	enemy_health_label.text = " | ".join(enemy_parts)


func _update_enemy_plan_label() -> void:
	var parts: PackedStringArray = []
	for ai in battle_manager.enemy_ai_controllers:
		parts.append(ai.get_plan_summary())
	enemy_plan_label.text = "  ".join(parts)


func _is_alive(combatant: Node) -> bool:
	return is_instance_valid(combatant) and combatant.has_method("is_alive") and bool(combatant.call("is_alive"))


func _refresh_world_plan_highlights() -> void:
	var world_interaction := get_node_or_null(world_unit_interaction_path) as WorldUnitInteraction3D
	if world_interaction != null:
		world_interaction.refresh_locked_targets()

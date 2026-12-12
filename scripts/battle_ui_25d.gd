class_name BattleUI25D
extends CanvasLayer

signal selected_combatant_changed(combatant: Node3D)
## Emitted when the player dismisses the victory / defeat screen.
signal result_acknowledged(player_victory: bool)

const ENEMY_ENTRY_SCENE: PackedScene = preload("res://scenes/ui/battle/enemy_intent_entry.tscn")
const HINT_IDLE := "点击卡牌进行规划　·　右键行动槽撤回"
const HINT_TARGETING := "右键确认目标　·　Esc 取消"
const HINT_RESOLVING := "行动结算中……"
const MESSAGE_COLORS := {
	&"miss": Color(0.75, 0.78, 0.82), &"gain": Color(1.0, 0.86, 0.4),
	&"shield": Color(0.62, 0.78, 1.0), &"info": Color(0.9, 0.9, 0.9),
}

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
## Optional class / enemy rules and their aiming preview. Absent in legacy battles.
@onready var ability_system: AbilitySystem = get_node_or_null("../AbilitySystem") as AbilitySystem
@onready var ability_preview: AbilityPreview3D = get_node_or_null("../AbilityPreview3D") as AbilityPreview3D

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
# Multi-stage aiming of the ability card being planned.
var _aim_card: CardData
var _aim_stages: Array[Dictionary] = []
var _aim_results: Array[Dictionary] = []
var _aim_origin: Vector3 = Vector3.ZERO
var _aim_last_state: Dictionary = {}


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
			controller.ability_system = ability_system
			if planning_controllers.size() <= players.size():
				controller.planning_caster = players[planning_controllers.size() - 1]
	if ability_system != null:
		ability_system.state_changed.connect(_refresh_card_notes)
		ability_system.unit_message.connect(_on_unit_message)
		battle_manager.roster_changed.connect(_on_roster_changed)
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
	if ability_system != null and player_3d.definition != null:
		cards = ability_system.get_hand(player_3d)
		# 八张手牌：压缩到行动槽与结算按钮之间。
		hand_manager.max_hand_width = 920.0
	_cancel_ability_aim()
	hand_manager.set_starting_cards(cards)
	_refresh_card_notes()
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
	if card_data.effect_type == CardData.EffectType.ABILITY:
		_begin_ability_aim(card_data, origin)
		return
	targeting_controller.begin_targeting(card_data, player_3d, origin)
	_set_status("%s　瞄准：%s" % [player_3d.combatant_label, card_data.display_name])
	hint_label.text = HINT_TARGETING


func _try_confirm_targeting(screen_position: Vector2) -> void:
	var card_data := hand_manager.get_selected_card_data()
	if card_data == null or not targeting_controller.is_targeting() or not planning_controller.can_plan_card(card_data):
		return
	targeting_controller.refresh_targeting(screen_position)
	if _aim_card != null:
		_confirm_ability_stage()
		get_viewport().set_input_as_handled()
		return
	var command := planning_controller.confirm_targeting(card_data, player_3d, targeting_controller)
	if command != null:
		get_viewport().set_input_as_handled()


func _on_aim_state_changed(state: Dictionary) -> void:
	hand_manager.update_selected_aim_preview(state)
	if bool(state.get("active", false)):
		_aim_last_state = state


func _on_targeting_cancelled() -> void:
	if _aim_card != null and _aim_switching:
		return
	_cancel_ability_aim()
	hand_manager.clear_selection()
	if not battle_manager.get_is_resolving():
		hint_label.text = HINT_IDLE
		_set_status("")


func _on_command_planned(beat_index: int, command: CardCommand, source: PlanningController3D) -> void:
	if source == planning_controller:
		AudioManager.play_sfx(&"card_place")
		action_slots_manager.commit_command(beat_index, command)
		_cancel_ability_aim()
		hand_manager.clear_selection()
		targeting_controller.cancel_targeting()
	_refresh_planned_preview()
	_refresh_world_plan_highlights()
	_update_start_button()


func _on_pop_requested(beat_index: int) -> void:
	if planning_controller != null:
		planning_controller.pop_command(beat_index)


func _on_command_removed(beat_index: int, _command: CardCommand, source: PlanningController3D) -> void:
	if source == planning_controller:
		AudioManager.play_sfx(&"card_cancel")
		action_slots_manager.apply_card_pop(beat_index, true)
	_refresh_planned_preview()
	_refresh_world_plan_highlights()
	_update_start_button()


func _on_planning_cleared(source: PlanningController3D) -> void:
	if source == planning_controller:
		action_slots_manager.clear_all(false)
	_refresh_planned_preview()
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


# ---------- 能力牌：分段瞄准、提示与状态 ----------

var _aim_switching: bool = false


func _begin_ability_aim(card_data: CardData, origin: Vector3) -> void:
	_aim_card = card_data
	_aim_stages = AbilityCommands.stages_of(card_data)
	_aim_results = []
	_aim_origin = origin
	_aim_last_state = {}
	if _aim_stages.is_empty():
		# 无需瞄准的牌直接进入行动槽。
		_finish_ability_aim()
		return
	_begin_ability_stage()


func _begin_ability_stage() -> void:
	var stage := _aim_stages[_aim_results.size()]
	var stage_card := _aim_card.duplicate() as CardData
	var stage_origin := _aim_origin
	if _aim_results.size() > 0:
		var previous := _aim_results[_aim_results.size() - 1]
		match str(stage.get("origin", "caster")):
			"point":
				stage_origin = previous.get("point", _aim_origin)
			"predicted":
				var kit := ability_system.get_kit(player_3d)
				var predicted: Variant = kit.predict_end(_aim_card, _aim_origin, AbilityCommands.to_aim(_aim_results))
				if predicted != null:
					stage_origin = predicted
	if str(stage.get("type", "direction")) == "position":
		stage_card.targeting_type = CardData.TargetingType.POSITION
		stage_card.cast_target_policy = CardData.CastTargetPolicy.POSITION_CLAMPED
		stage_card.move_distance = 0.0
		stage_card.range_distance = float(stage.get("range", _aim_card.range_distance))
	else:
		stage_card.targeting_type = CardData.TargetingType.DIRECTION
	if ability_preview != null:
		ability_preview.begin(_aim_card, player_3d, _aim_origin, _aim_results, stage, {"planned_ids": _planned_card_ids()})
	_aim_switching = true
	targeting_controller.begin_targeting(stage_card, player_3d, stage_origin)
	_aim_switching = false
	var hint := str(stage.get("hint", "瞄准"))
	_set_status("%s　%s：%s" % [player_3d.combatant_label, _aim_card.display_name, hint])
	hint_label.text = HINT_TARGETING if _aim_stages.size() == 1 else "%s　（第 %d / %d 步）" % [HINT_TARGETING, _aim_results.size() + 1, _aim_stages.size()]


func _confirm_ability_stage() -> void:
	var state := targeting_controller.get_aim_state()
	if not bool(state.get("active", false)):
		return
	_aim_last_state = state
	var stage := _aim_stages[_aim_results.size()]
	var result := AbilityPreview3D.stage_result(stage, state)
	if (result.get("direction", Vector3.ZERO) as Vector3).length() <= 0.001 and result["type"] != "position":
		return
	_aim_results.append(result)
	if _aim_results.size() < _aim_stages.size():
		_begin_ability_stage()
	else:
		_finish_ability_aim()


func _finish_ability_aim() -> void:
	var card_data := _aim_card
	var command := AbilityCommands.build(ability_system, card_data, player_3d, _aim_origin, _aim_results)
	var preview_aim := AbilityCommands.to_aim(_aim_results)
	preview_aim["planned_ids"] = _planned_card_ids()
	command.extra_data["preview_aim"] = preview_aim
	command.set_frozen_aim(_aim_last_state if not _aim_last_state.is_empty() else {"active": false})
	_aim_card = null
	if not planning_controller.add_prepared_command(command):
		hand_manager.clear_selection()
		targeting_controller.cancel_targeting()
		_set_status(planning_controller.get_planning_rejection_reason(card_data), true)


func _cancel_ability_aim() -> void:
	_aim_card = null
	_aim_results = []
	if ability_preview != null:
		ability_preview.clear_aim()


func _planned_card_ids() -> Array:
	var ids := []
	if planning_controller != null:
		for command in planning_controller.get_beat_commands(0):
			ids.append(command.card_data.card_id)
	return ids


func _refresh_planned_preview() -> void:
	if ability_preview != null and planning_controller != null:
		ability_preview.show_planned(player_3d, planning_controller.get_beat_commands(0))


## Cooldown / resource badges on the selected hero's hand.
func _refresh_card_notes() -> void:
	if ability_system == null or not is_instance_valid(player_3d) or planning_controller == null:
		return
	for card_data in hand_manager.starting_cards:
		if card_data == null or card_data.effect_type != CardData.EffectType.ABILITY:
			continue
		var blocked := not ability_system.get_plan_rejection(player_3d, card_data, [] as Array[CardCommand]).is_empty()
		hand_manager.set_card_note(card_data, ability_system.get_card_note(player_3d, card_data), blocked)


func _on_unit_message(unit: Node3D, text: String, kind: StringName) -> void:
	if kind == &"status":
		return
	feedback_layer.spawn_floating_text(unit, text, MESSAGE_COLORS.get(kind, Color.WHITE), 22)


func _on_roster_changed() -> void:
	_build_enemy_panel()
	feedback_layer.bind_combatants(battle_manager.enemy_combatants)
	var world_interaction := get_node_or_null(world_unit_interaction_path) as WorldUnitInteraction3D
	for enemy in battle_manager.enemy_combatants:
		if world_interaction != null:
			world_interaction.register_combatant(enemy)
		for listener_name: String in ["VFXManager", "CombatAnimationDirector"]:
			var listener := get_node_or_null("../" + listener_name)
			if listener != null and listener.has_method("register_unit"):
				listener.call("register_unit", enemy)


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

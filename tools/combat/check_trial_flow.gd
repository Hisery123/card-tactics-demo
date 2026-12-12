extends SceneTree
## UI-level smoke test of the forest trial entry:
## main menu -> 森林试炼 -> pick party and encounter -> battle -> plan cards
## through the real hand / targeting UI (one-step, two-step and no-target
## cards, undo, rejections, hero switch) -> resolve -> result -> back to the
## menu, plus the restart button.
##   godot --headless --script res://tools/combat/check_trial_flow.gd
## Classes are accessed dynamically: autoloads are not registered yet when a
## --script file is compiled.

var failures: Array[String] = []


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("check_trial_flow FAILED: " + message)


func frames(count: int) -> void:
	for index in count:
		await process_frame


func _initialize() -> void:
	_run.call_deferred()


func click_card(ui: Node, card_id: String) -> void:
	for view in ui.hand_manager.card_views:
		if view.card_data.card_id == card_id:
			ui.hand_manager._on_card_view_clicked(view.card_data, view)
			await frames(3)
			return
	expect(false, "card %s is in the hand" % card_id)


func confirm(ui: Node, world_target: Vector3) -> void:
	var camera := root.get_camera_3d()
	ui._try_confirm_targeting(camera.unproject_position(world_target))
	await frames(3)


func _run() -> void:
	change_scene_to_file("res://scenes/ui/menu/main_menu.tscn")
	await frames(20)
	var menu = current_scene
	expect(menu.trial_button != null and menu.trial_button.text == "森林试炼", "main menu offers the forest trial")
	menu.fade_duration = 0.05
	menu.trial_button.pressed.emit()
	await frames(30)
	var trial = current_scene
	expect(trial.name == "ForestTrialMenu", "trial button opens the class select screen")
	expect(trial.catalog.classes.size() == 5 and trial.catalog.enemies.size() == 5, "five classes and five enemies listed")
	expect(trial.catalog.encounters.size() >= 9, "single enemies and group encounters listed")
	trial._set_party_size(2)
	trial._set_hero(0, &"pact")
	trial._set_hero(1, &"stalker")
	trial._set_encounter(&"bandit_duo")
	await frames(3)
	expect(trial._detail.get_child_count() > 3, "detail panel describes the selection")
	trial._start_button.pressed.emit()
	await frames(40)

	var battle = current_scene
	expect(battle.name == "ForestTrialBattle", "start enters the trial battle")
	var ui = battle.get_node("BattleUI25D")
	var manager = battle.get_node("BattleManager25D")
	var sys = battle.get_node("AbilitySystem")
	ui.battle_tutorial.visible = false
	expect(manager.player_combatants.size() == 2 and manager.enemy_combatants.size() == 2, "two heroes against the bandit duo")
	expect(manager.player_combatants[0].combatant_label == "魔契弩手" and manager.player_combatants[1].combatant_label == "幽域追猎者", "heroes use the chosen classes")
	expect(manager.player_combatants[0].max_health == 60 and manager.enemy_combatants[0].max_health == 42, "class and enemy stats applied")
	expect(ui.hand_manager.card_views.size() == 8, "hand holds move, attack and six class cards")
	expect(ui.enemy_panel.get_child_count() >= 2, "enemy panel lists both enemies")
	var hero: Node3D = manager.player_combatants[0]
	var foe: Node3D = manager.enemy_combatants[0]
	var controller = ui.planning_controller

	# No-target instant goes straight into the slot.
	await click_card(ui, "pact_farcast")
	expect(controller.get_planned_command_count() == 1, "no-target card is planned on click")
	# One-step direction card.
	await click_card(ui, "pact_burst")
	expect(battle.get_node("TargetingController3D").is_targeting(), "direction card starts aiming")
	battle.get_node("TargetingController3D").refresh_targeting(root.get_camera_3d().unproject_position(foe.global_position))
	await frames(2)
	expect(battle.get_node("AbilityPreview3D").get_child_count() > 0, "aiming shows the ability preview")
	await confirm(ui, foe.global_position)
	expect(controller.get_planned_command_count() == 2, "direction card planned after right click")
	# Third card and second normal card are refused with a reason.
	await click_card(ui, "pact_bolt")
	expect(controller.get_planned_command_count() == 2 and not ui.status_label.text.is_empty(), "third card refused with a message")
	# Undo, then a two-step card.
	ui._on_pop_requested(0)
	await frames(2)
	expect(controller.get_planned_command_count() == 1, "right click on the slot takes the last card back")
	await click_card(ui, "pact_split")
	await confirm(ui, foe.global_position)
	expect(controller.get_planned_command_count() == 1 and battle.get_node("TargetingController3D").is_targeting(), "two-step card waits for its second aim")
	await confirm(ui, foe.global_position + Vector3(0.0, 0.0, 3.0))
	expect(controller.get_planned_command_count() == 2, "two-step card planned after the second aim")
	var split: CardCommand = controller.get_beat_commands(0)[1]
	expect(split.extra_data.has("aim2_direction"), "second direction stored on the command")
	# Esc cancels aiming without planning.
	ui._on_pop_requested(0)
	await click_card(ui, "pact_burst")
	battle.get_node("TargetingController3D").cancel_targeting()
	await frames(2)
	expect(controller.get_planned_command_count() == 1, "cancelled aim plans nothing")
	await click_card(ui, "pact_burst")
	await confirm(ui, foe.global_position)

	# Second hero: own hand, own resources, a position card with a prediction.
	ui.set_selected_human_combatant(manager.player_combatants[1])
	await frames(3)
	expect(ui.hand_manager.card_views[2].card_data.card_id == "stalker_step", "switching hero swaps the hand")
	expect(not ui.start_button.disabled == false, "round cannot start until every hero has a card")
	await click_card(ui, "stalker_step")
	await confirm(ui, manager.player_combatants[1].global_position + Vector3(0.0, 0.0, -4.0))
	expect(ui.planning_controller.get_planned_command_count() == 1, "position card planned")
	expect(ui.planning_controller.get_beat_commands(0)[0].extra_data.has("predicted_end"), "movement card predicts where the hero ends")
	expect(not ui.start_button.disabled, "start button enabled once both heroes planned")

	var foe_health: int = foe.get_current_hp()
	ui.start_button.pressed.emit()
	await frames(5)
	expect(manager.get_is_resolving(), "round resolves")
	var guard := 0
	while manager.get_is_resolving() and guard < 2400:
		await process_frame
		guard += 1
	expect(not manager.get_is_resolving(), "round finished")
	expect(sys.round_index == 2, "ability system advanced to round 2")
	expect(sys.objects_of_kind(&"retreat_mark").size() == 1, "stalker left a retreat mark")
	expect(foe.get_current_hp() < foe_health or sys.get_state(hero).get_resource(&"charge") >= 2, "round had an effect")
	await frames(5)
	expect(ui.round_label.text.contains("2"), "HUD shows round 2")

	# Restart button rebuilds the battle from scratch.
	battle.restart()
	await frames(40)
	battle = current_scene
	expect(battle.name == "ForestTrialBattle" and battle.get_node("AbilitySystem").round_index == 1, "restart begins a fresh battle")
	manager = battle.get_node("BattleManager25D")
	ui = battle.get_node("BattleUI25D")
	expect(manager.enemy_combatants[0].get_current_hp() == 42, "restart restores enemy health")

	# Win, acknowledge the result, return to the class select screen.
	for enemy in manager.enemy_combatants:
		enemy.take_damage(999)
	manager._update_battle_end_state()
	manager.battle_state_changed.emit()
	await create_timer(1.6).timeout
	expect(ui.result_overlay.visible, "result screen shown")
	ui.result_overlay.acknowledged.emit()
	await frames(30)
	expect(current_scene.name == "ForestTrialMenu", "continue returns to the class select screen")
	expect(current_scene._hero_ids[0] == &"pact" and current_scene._party_size == 2, "the previous line-up is remembered")

	if failures.is_empty():
		print("check_trial_flow: OK (0 failures)")
	else:
		printerr("check_trial_flow: %d failure(s)" % failures.size())
	quit(0 if failures.is_empty() else 1)

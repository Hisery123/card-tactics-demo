extends SceneTree
## End-to-end UI smoke test: exploration HUD -> in-place combat -> plan cards ->
## resolve a round -> victory screen -> back to exploration -> pause -> main menu.
##   godot --headless --script res://tools/cloud/check_ui_flow.gd
## With a display (tools/cloud/screenshot_ui_flow.sh) it also saves screenshots:
##   ... --script res://tools/cloud/check_ui_flow.gd -- <output_dir>
## World classes are accessed dynamically because autoloads are not registered
## yet when a --script file is compiled.

var out_dir: String = ""
var failures: Array[String] = []


func expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		printerr("check_ui_flow FAILED: " + message)


func shot(name: String) -> void:
	if out_dir.is_empty() or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out_dir.path_join(name + ".png"))
	print("shot ", name)

func frames(n: int) -> void:
	for i in n:
		await process_frame

func plan(ui, card_index: int, world_target: Vector3) -> void:
	var card: CardView = ui.hand_manager.card_views[card_index]
	ui.hand_manager._on_card_view_clicked(card.card_data, card)
	await frames(3)
	var cam := root.get_camera_3d()
	ui._try_confirm_targeting(cam.unproject_position(world_target))
	await frames(3)

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		out_dir = args[0]
	change_scene_to_file("res://scenes/world/world_vertical_slice.tscn")
	await frames(40)
	var world = current_scene
	root.get_node("WorldState").add_gold(35)
	world.hud.show_toast("传送点 A 已激活", UIPalette.GOLD_BRIGHT)
	world.hud.set_prompt("荒野宝箱", true)
	await frames(25)
	expect(world.hud.gold_label.text == "35", "resource bar shows gold")
	var audio = root.get_node("AudioManager")
	expect(audio.current_music == &"music_forest" and audio.current_ambience == &"ambience_forest", "forest music and ambience play in the valley")
	expect(AudioServer.get_bus_index(&"Music") > 0 and AudioServer.get_bus_index(&"SFX") > 0, "music and sfx buses exist")
	expect(world.hud.explore_tutorial.visible, "exploration tutorial is shown on a new game")
	world.hud.explore_tutorial.dismiss()
	var tracker = world.hud.get_node("Root/ObjectiveTracker")
	expect(tracker.objective_label.text.contains("传送石"), "first objective asks for the camp waypoint")
	var state = root.get_node("WorldState")
	state.mark_flag(state.activated_waypoints, &"waypoint_safe_area")
	await frames(2)
	expect(tracker.objective_label.text.contains("掠夺者"), "objective advances after the waypoint is activated")
	await shot("world_hud")
	world.hud.open_shop(10)
	world.hud.set_shop_result("购买成功", true)
	await frames(20)
	expect(world.hud.is_panel_open(), "shop panel opens")
	await shot("world_shop")
	world.hud.close_panels()
	world.hud.open_waypoints([{"name": "传送点 A", "enabled": true, "current": true}, {"name": "传送点 B", "enabled": true, "current": false}] as Array[Dictionary])
	await frames(20)
	await shot("world_waypoint")
	world.hud.close_panels()
	# --- combat
	var encounter = world.get_node("GameplayLayer/WildernessEncounter")
	var controller = world.get_node("WorldCombatController")
	controller.start_combat(encounter)
	await frames(30)
	expect(audio.current_music == &"music_battle", "battle music plays during combat")
	await shot("battle_start")
	var session: Node = controller.combat_session
	var ui = session.get_node("BattleUI25D")
	var bm: BattleManager25D = controller.battle_manager
	var enemy: Node3D = bm.enemy_combatants[0]
	await frames(70)
	await plan(ui, 0, (bm.player_combatants[0].global_position + enemy.global_position) * 0.5)
	await plan(ui, 2, enemy.global_position)
	expect(ui.planning_controller.get_beat_commands(0).size() == 2, "hero 1 planned two cards")
	expect(ui.action_slots_manager.get_slot_at(0).get_card_count() == 2, "action slot shows two cards")
	ui._select_hero(1)
	await frames(3)
	await plan(ui, 4, bm.enemy_combatants[1].global_position)
	expect(ui.planning_controller.get_beat_commands(0).size() == 1, "hero 2 planned one card")
	ui._select_hero(0)
	await frames(10)
	var hover: CardView = ui.hand_manager.card_views[3]
	hover._on_hover_changed(true)
	var sel: CardView = ui.hand_manager.card_views[1]
	ui.hand_manager._on_card_view_clicked(sel.card_data, sel)
	await frames(20)
	await shot("battle_plan")
	hover._on_hover_changed(false)
	ui.targeting_controller.cancel_targeting()
	await frames(3)
	expect(not ui.start_button.disabled, "resolve button enabled with valid plans")
	ui.start_button.pressed.emit()
	await frames(20)
	await shot("battle_resolving")
	var waited := 0
	waited = 0
	while bm.get_is_resolving() and waited < 900:
		await process_frame
		waited += 1
	await frames(20)
	expect(not bm.get_is_resolving() and ui.round_number == 2, "round 2 planning begins after resolution")
	await shot("battle_round2")
	# force a quick end: defeat all enemies, resolve one more round
	for e in bm.enemy_combatants:
		e.take_damage(999)
	await plan(ui, 0, bm.player_combatants[0].global_position + Vector3(1, 0, 0))
	ui._select_hero(1)
	await frames(2)
	await plan(ui, 0, bm.player_combatants[1].global_position + Vector3(1, 0, 0))
	ui.start_button.pressed.emit()
	waited = 0
	while not ui.result_overlay.visible and waited < 900:
		await process_frame
		waited += 1
	await frames(40)
	expect(ui.result_overlay.visible, "victory screen appears")
	await shot("battle_result")
	ui.result_overlay.continue_button.pressed.emit()
	await frames(30)
	expect(world.is_exploration_active(), "returns to exploration after the result screen")
	expect(audio.current_music == &"music_forest", "forest music returns after combat")
	expect(tracker.objective_label.text.contains("守卫"), "objective advances after the first encounter")
	# A second encounter in the same scene gets a fresh combat session.
	controller.start_combat(world.get_node("GameplayLayer/GateEncounter"))
	await frames(20)
	var second_manager: BattleManager25D = controller.battle_manager
	var all_alive := second_manager.enemy_combatants.size() == 3
	for gate_enemy in second_manager.enemy_combatants:
		all_alive = all_alive and gate_enemy.is_alive()
	expect(not world.is_exploration_active() and all_alive, "second encounter starts with a fresh session")
	for gate_enemy in second_manager.enemy_combatants:
		gate_enemy.take_damage(999)
	var second_ui = controller.combat_session.get_node("BattleUI25D")
	second_ui._select_hero(0)
	await plan(second_ui, 0, second_manager.player_combatants[0].global_position + Vector3(1, 0, 0))
	second_ui._select_hero(1)
	await plan(second_ui, 0, second_manager.player_combatants[1].global_position + Vector3(1, 0, 0))
	second_ui.start_button.pressed.emit()
	waited = 0
	while not second_ui.result_overlay.visible and waited < 900:
		await process_frame
		waited += 1
	second_ui.result_overlay.continue_button.pressed.emit()
	await frames(30)
	expect(world.is_exploration_active() and tracker.objective_label.text.contains("矿洞"), "objective points to the mine after the gate fight")
	expect(root.get_node("WorldState").gold == 75, "both encounter rewards granted")
	world.get_node("PauseMenu").open()
	await frames(20)
	expect(paused, "pause menu pauses the game")
	await shot("pause_menu")
	world.get_node("PauseMenu")._on_main_menu_pressed()
	await frames(30)
	expect(current_scene.scene_file_path == "res://scenes/ui/menu/main_menu.tscn" and not paused, "pause menu returns to the main menu")
	# --- environment content: the valley and the mine build their three layers
	change_scene_to_file("res://scenes/world/world_vertical_slice.tscn")
	await frames(30)
	var valley = current_scene
	expect(valley.get_node_or_null("TerrainLayer/Surface/GeneratedTerrain/BlendedTerrainSurface") != null, "valley terrain surface is generated")
	expect(valley.get_node("DecorationLayer/Props/GeneratedProps").get_child_count() > 500, "valley decoration props are placed")
	expect(valley.get_node("DecorationLayer/GroundCover").get_child_count() == 1, "valley ground cover is scattered")
	change_scene_to_file("res://scenes/world/dungeons/test_mine_dungeon.tscn")
	await frames(30)
	var mine = current_scene
	expect(mine.get_node_or_null("TerrainLayer/Surface/GeneratedTerrain/BlendedTerrainSurface") != null, "mine terrain surface is generated")
	expect(mine.get_node("DecorationLayer/Props/GeneratedProps").get_child_count() > 60, "mine decoration props are placed")
	var mine_controller = mine.get_node("WorldCombatController")
	mine_controller.start_combat(mine.get_node("GameplayLayer/EncounterTrigger"))
	await frames(20)
	expect(not mine.is_exploration_active() and mine_controller.combat_session.visible, "mine encounter starts in-place combat")
	# --- demo completion: clearing the mine encounter turns the exit into the ending
	expect(audio.current_ambience == &"ambience_cave", "cave ambience plays in the mine")
	var exit_portal = mine.get_node("GameplayLayer/ExitPortal")
	state.mark_flag(state.cleared_encounters, &"encounter_mine_01")
	exit_portal.interact(null)
	await frames(30)
	expect(current_scene.scene_file_path == "res://scenes/ui/menu/demo_complete.tscn", "leaving the cleared mine shows the demo complete screen")
	expect(state.story_flags.has(&"demo_complete") and audio.current_music == &"music_menu", "completion is recorded and the ending music plays")
	await shot("demo_complete")
	current_scene.restart_button.pressed.emit()
	await frames(30)
	expect(current_scene.scene_file_path == "res://scenes/world/world_vertical_slice.tscn" and state.gold == 0 and state.story_flags.size() <= 1, "restart begins a fresh game")
	print("check_ui_flow: %s (%d failures)" % ["OK" if failures.is_empty() else "FAILED", failures.size()])
	quit(1 if not failures.is_empty() else 0)

extends SceneTree
## Software-rendered screenshots of the forest trial for visual review:
## class select, a battle while aiming, enemy telegraphs and the result screen.
## Run: tools/combat/screenshot_trial.sh <out_dir>

var out_dir: String = "user://"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	_run.call_deferred()


func _frames(count: int) -> void:
	for index in range(count):
		await process_frame


func _shot(name: String) -> void:
	await _frames(3)
	var image := root.get_texture().get_image()
	image.save_png("%s/%s.png" % [out_dir, name])
	print("saved %s/%s.png" % [out_dir, name])


func _run() -> void:
	change_scene_to_file("res://scenes/ui/menu/forest_trial_menu.tscn")
	await _frames(20)
	await _shot("trial_01_class_select")

	var config: Script = load("res://scripts/combat/trial/forest_trial_config.gd")
	var heroes: Array[StringName] = [&"knell", &"weaver"]
	config.set("hero_ids", heroes)
	config.set("encounter_id", &"forest_mixed")
	change_scene_to_file("res://scenes/combat/forest_trial_battle.tscn")
	await _frames(40)
	var battle := current_scene
	var tutorial: Node = battle.get_node("BattleUI25D").get_node_or_null("%BattleTutorial")
	if tutorial != null:
		tutorial.visible = false
	var sys := battle.get_node("AbilitySystem")
	var manager := battle.get_node("BattleManager25D")
	var ui := battle.get_node("BattleUI25D")
	var hero: Node3D = battle.get_node("Player3D")
	var enemy: Node3D = battle.get_node("Enemy3D")
	# Aim a two-stage card so the preview is on screen.
	var rune: CardData = sys.call("get_state", hero).call("find_card", "knell_rune")
	ui.call("_begin_ability_aim", rune, hero.global_position)
	var targeting := battle.get_node("TargetingController3D")
	var camera: Camera3D = battle.get_node("CameraRig/Camera3D")
	root.warp_mouse(camera.unproject_position(enemy.global_position + Vector3(-2.0, -1.0, 0.0)))
	await _frames(6)
	ui.call("_confirm_ability_stage")
	root.warp_mouse(camera.unproject_position(enemy.global_position + Vector3(-2.0, -1.0, 3.0)))
	await _frames(6)
	await _shot("trial_02_aiming_band")
	ui.call("_confirm_ability_stage")
	await _frames(4)
	# Resolve a few rounds with the real AI to show telegraphs and objects.
	var bot_script: Script = load("res://tools/combat/hero_bot.gd")
	var controllers: Array = manager.get("player_planning_controllers")
	var players: Array = manager.get("player_combatants")
	for round_index in range(3):
		for index in range(players.size()):
			if not bool(players[index].call("is_alive")):
				continue
			var bot: RefCounted = bot_script.new()
			bot.set("unit", players[index])
			bot.set("sys", sys)
			bot.set("state", sys.call("get_state", players[index]))
			bot.set("kit", sys.call("get_kit", players[index]))
			controllers[index].call("clear_planning")
			for command: CardCommand in bot.call("plan"):
				controllers[index].call("add_prepared_command", command)
			if int(controllers[index].call("get_planned_command_count")) == 0:
				var wait_card: CardData = sys.call("get_state", players[index]).get("move_card")
				controllers[index].call("add_prepared_command", AbilityCommands.move_command(wait_card, players[index], players[index].global_position, players[index].global_position))
		manager.call("start_round")
		await _frames(28)
		await _shot("trial_03_round%d_resolving" % (round_index + 1))
		while bool(manager.call("get_is_resolving")):
			await process_frame
		await _frames(10)
		await _shot("trial_04_round%d_planning" % (round_index + 1))
		if bool(manager.call("get_is_battle_ended")):
			break
	# Force a result screen.
	for foe: Node in manager.get("enemy_combatants"):
		foe.call("take_damage", 999)
	manager.call("_update_battle_end_state")
	manager.emit_signal("battle_state_changed")
	await _frames(90)
	await _shot("trial_05_result")
	quit()

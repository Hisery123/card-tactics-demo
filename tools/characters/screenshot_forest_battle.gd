extends SceneTree
## In-game screenshots of the forest characters in real trial battles (hero
## side piloted by the test bot, enemies by their AI): one wide shot at the
## default camera and several close shots while rounds resolve.
##   tools/characters/screenshot_forest_battle.sh <out_dir>

const MATCHUPS: Array = [
	["weaver_tide_vs_wolf_pack", [&"weaver", &"tide"], &"wolf_pack"],
	["pact_stalker_vs_bandits", [&"pact", &"stalker"], &"bandit_duo"],
	["knell_weaver_vs_treant_hunt", [&"knell", &"weaver"], &"treant_hunt"],
]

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
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved %s/%s.png" % [out_dir, name])


func _run() -> void:
	var config: Script = load("res://scripts/combat/trial/forest_trial_config.gd")
	var bot_script: Script = load("res://tools/combat/hero_bot.gd")
	for matchup: Array in MATCHUPS:
		var heroes: Array[StringName] = []
		heroes.assign(matchup[1])
		config.set("hero_ids", heroes)
		config.set("encounter_id", matchup[2])
		change_scene_to_file("res://scenes/combat/forest_trial_battle.tscn")
		await _frames(45)
		var battle := current_scene
		var ui := battle.get_node("BattleUI25D")
		ui.get_node("%BattleTutorial").visible = false
		var rig := battle.get_node("CameraRig")
		rig.set("edge_scroll_enabled", false)
		var sys := battle.get_node("AbilitySystem")
		var manager := battle.get_node("BattleManager25D")
		await _frames(10)
		await _shot("%s_0_wide" % matchup[0])
		rig.call("_set_zoom_target", float(rig.get("min_zoom")))
		var controllers: Array = manager.get("player_planning_controllers")
		var players: Array = manager.get("player_combatants")
		for round_index in range(3):
			if bool(manager.call("get_is_battle_ended")):
				break
			# Keep the action in frame: look at the middle of everyone alive.
			var centre := Vector3.ZERO
			var alive := 0
			for unit: Node3D in players + manager.get("enemy_combatants"):
				if bool(unit.call("is_alive")):
					centre += unit.global_position
					alive += 1
			rig.set("global_position", Vector3(centre.x / maxf(alive, 1), 0.0, centre.z / maxf(alive, 1)))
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
			var captured := 0
			var waited := 0
			while bool(manager.call("get_is_resolving")) and waited < 400:
				await process_frame
				waited += 1
				if waited in [5, 11, 18] and captured < 3:
					captured += 1
					await _shot("%s_r%d_%d" % [matchup[0], round_index + 1, captured])
			await _frames(8)
	quit()

extends SceneTree
## Headless smoke tests with the real enemy AI: 25 class x enemy duels, the
## group encounters and a two-hero party. Each battle must run to a result
## (or keep making progress) without errors or stuck rounds.
## Run: godot --headless --path . --script res://tools/combat/test_duels.gd

const CLASSES := ["weaver", "tide", "pact", "stalker", "knell"]
const ENEMIES := ["wolf", "wolf_king", "raider", "archer", "treant"]
const MAX_ROUNDS := 40

var box: RefCounted
var bot_script: Script


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	box = load("res://tools/combat/combat_sandbox.gd").new(self)
	bot_script = load("res://tools/combat/hero_bot.gd")
	print("-- 25 duels")
	for hero_id: String in CLASSES:
		for foe_id: String in ENEMIES:
			await _battle("%s vs %s" % [hero_id, foe_id], [hero_id], [foe_id])
	print("-- group encounters")
	var catalog: Resource = box.catalog
	for encounter: Resource in catalog.get("encounters"):
		var foes: Array = []
		for definition: Resource in encounter.get("enemies"):
			foes.append(String(definition.get("unit_id")))
		if foes.size() < 2:
			continue
		await _battle("party vs %s" % encounter.get("display_name"), ["weaver", "pact"], foes)
		await _battle("solo stalker vs %s" % encounter.get("display_name"), ["stalker"], foes)
	await _battle("same-class party vs 狼群", ["tide", "tide"], ["wolf_king", "wolf", "wolf"])
	await _restart_check()
	await box.stop()
	print("DUEL TESTS checks=%d failures=%d" % [box.checks, box.failures])
	quit(1 if box.failures > 0 else 0)


func _battle(title: String, heroes: Array, foes: Array) -> void:
	box.label = title
	await box.start(heroes, foes, [], [], false)
	var bots: Array = []
	var units: Array = box.manager.get("player_combatants")
	for unit: Node in units:
		var bot: RefCounted = bot_script.new()
		bot.set("unit", unit)
		bot.set("sys", box.sys)
		bot.set("state", box.state(unit))
		bot.set("kit", box.kit(unit))
		bots.append(bot)
	var total_start := _total_health()
	var rounds := 0
	var stuck := false
	while not bool(box.manager.call("get_is_battle_ended")) and rounds < MAX_ROUNDS:
		box.begin_plan()
		for index in range(bots.size()):
			if bool(units[index].call("is_alive")):
				box.brain(index).set("commands", bots[index].call("plan"))
		if not await box.run_round():
			stuck = true
			break
		rounds += 1
	var ended := bool(box.manager.call("get_is_battle_ended"))
	box.check(not stuck, "a round was rejected or never finished")
	box.check(_total_health() < total_start, "nobody took damage in %d rounds" % rounds)
	box.check(ended, "no result within %d rounds" % MAX_ROUNDS)
	print("  %-34s %-10s rounds=%-2d heroes_hp=%s foes=%d" % [
		title, str(box.manager.call("get_phase_text")) if ended else "未分胜负", rounds, _hp_list(units),
		(box.manager.get("enemy_combatants") as Array).size(),
	])


func _total_health() -> int:
	var total := 0
	for unit: Node in box.manager.get("player_combatants") + box.manager.get("enemy_combatants"):
		total += maxi(int(unit.call("get_current_hp")), 0)
	return total


func _hp_list(units: Array) -> String:
	var parts: PackedStringArray = []
	for unit: Node in units:
		parts.append(str(int(unit.call("get_current_hp"))))
	return "/".join(parts)


## A finished battle can be started again from scratch (retry button path).
func _restart_check() -> void:
	box.label = "restart"
	await box.start(["tide"], ["wolf"], [], [], false)
	var first_battle: Node = box.battle
	box.begin_plan()
	box.brain().use_dir(box.card(box.hero(), "tide_arrow"), box.foe().global_position)
	await box.run_round()
	await box.start(["tide"], ["wolf"], [], [], false)
	box.check(box.battle != first_battle, "new battle instance")
	box.check_eq(int(box.sys.get("round_index")), 1, "restart begins at round 1")
	box.check_eq(box.hp(box.foe()), 18, "enemy health restored")
	box.begin_plan()
	box.check(await box.run_round(), "restarted battle resolves a round")
	print("  restart ok")

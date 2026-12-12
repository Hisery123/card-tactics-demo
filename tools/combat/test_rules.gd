extends SceneTree
## Headless tests: shared combat rules the classes and enemies must respect.
## Run: godot --headless --path . --script res://tools/combat/test_rules.gd

var box: RefCounted


func _initialize() -> void:
	_run.call_deferred()


func v(x: float, z: float) -> Vector3:
	return box.at(x, z)


func _run() -> void:
	box = load("res://tools/combat/combat_sandbox.gd").new(self)

	box.section("每轮最多两张牌、最多一张普通牌、允许双瞬发")
	await box.start(["tide"], ["raider"], [Vector2(-4, 0)], [Vector2(2, 0)])
	var hero: Node3D = box.hero()
	var controller: Node = (box.manager.get("player_planning_controllers") as Array)[0]
	controller.set("planning_caster", hero)
	controller.set("ability_system", box.sys)
	box.begin_plan()
	box.check(box.brain().use_dir(box.card(hero, "tide_arrow"), v(2, 0)), "first normal card accepted")
	box.check(not box.brain().use_dir(box.card(hero, "tide_rain"), v(2, 0)), "second normal card refused by the planner helper")
	controller.call("add_prepared_command", box.brain().commands[0])
	box.check_eq(str(controller.call("get_planning_rejection_reason", box.card(hero, "tide_rain"))), "本行动拍已经包含一张主行动牌。", "planning controller rejects a second normal card")
	box.check(str(controller.call("get_planning_rejection_reason", box.card(hero, "tide_counter"))).is_empty(), "an instant can join a normal card")
	controller.call("clear_planning")
	box.begin_plan()
	box.check(box.brain().use_dir(box.card(hero, "tide_counter"), v(2, 0)), "instant accepted")
	box.check(box.brain().use_point(box.card(hero, "tide_step"), v(-4, 5)), "second instant accepted")
	box.check(not box.brain().use_dir(box.card(hero, "tide_arrow"), v(2, 0)), "third card refused")
	await box.run_round()
	box.check_eq(box.hp(box.foe(0)), 42 - 4, "both instants resolved: shot hit")
	box.check(box.near(box.pos(hero), Vector2(-4, 2)), "both instants resolved: step moved")

	box.section("每张专属牌每轮一次")
	box.begin_plan()
	box.brain().use_dir(box.card(hero, "tide_counter"), v(2, 0))
	box.check(not box.brain().use_dir(box.card(hero, "tide_counter"), v(2, 0)), "same exclusive card twice refused")
	controller.call("add_prepared_command", box.brain().commands[0])
	box.check_eq(str(controller.call("get_planning_rejection_reason", box.card(hero, "tide_counter"))), "每张专属牌每轮只能使用一次。", "planning controller gives the reason")
	controller.call("clear_planning")

	box.section("出手点取执行时位置：先移动后射与反序")
	await box.start(["tide"], ["raider"], [Vector2(-4, 0)], [Vector2(2, 2)])
	hero = box.hero()
	box.begin_plan()
	box.brain().use_point(box.card(hero, "tide_step"), v(-4, 5))
	var arrow_after_move := AbilityCommands.build(box.sys, box.card(hero, "tide_arrow"), hero, v(-4, 2), [box.dir_aim(Vector3(1, 0, 0))] as Array[Dictionary])
	box.brain().commands.append(arrow_after_move)
	await box.run_round()
	box.check_eq(box.hp(box.foe(0)), 42 - 10, "move then shoot: arrow leaves from the new position and hits")
	await box.start(["tide"], ["raider"], [Vector2(-4, 0)], [Vector2(2, 2)])
	hero = box.hero()
	box.begin_plan()
	box.brain().commands.append(AbilityCommands.build(box.sys, box.card(hero, "tide_arrow"), hero, v(-4, 0), [box.dir_aim(Vector3(1, 0, 0))] as Array[Dictionary]))
	box.brain().use_point(box.card(hero, "tide_step"), v(-4, 5))
	await box.run_round()
	box.check_eq(box.hp(box.foe(0)), 42, "shoot then move: arrow leaves from the old position and misses")
	box.check(box.near(box.pos(hero), Vector2(-4, 2)), "the move still happens")

	box.section("首张牌被跳过：后续照常，跳过的牌不进休整")
	await box.start(["tide"], ["raider"], [Vector2(-4, 0)], [Vector2(2, 0)])
	hero = box.hero()
	hero.call("add_skip_next_command", 1)
	box.begin_plan()
	box.brain().use_point(box.card(hero, "tide_step"), v(-4, 5))
	box.brain().commands.append(AbilityCommands.build(box.sys, box.card(hero, "tide_arrow"), hero, v(-4, 0), [box.dir_aim(Vector3(1, 0, 0))] as Array[Dictionary]))
	await box.run_round()
	box.check(box.near(box.pos(hero), Vector2(-4, 0)), "skipped step did not move the hero")
	box.check_eq(box.hp(box.foe(0)), 42 - 10, "second card still resolved")
	box.check_eq(int(box.sys.call("get_cooldown_left", hero, box.card(hero, "tide_step"))), 0, "skipped card does not start resting")

	box.section("落空也消耗休整")
	await box.start(["tide"], ["raider"], [Vector2(-4, 0)], [Vector2(2, 8)])
	hero = box.hero()
	box.begin_plan()
	var aims: Array[Dictionary] = [box.point_aim(v(-4, -3)), box.dir_aim(Vector3(1, 0, 0))]
	box.brain().use_aims(box.card(hero, "tide_spin"), aims)
	await box.run_round()
	box.check_eq(box.hp(box.foe(0)), 42, "shot missed")
	box.check_eq(int(box.sys.call("get_cooldown_left", hero, box.card(hero, "tide_spin"))), 1, "missed card still rests")

	box.section("资源在执行时结算：不足则落空")
	await box.start(["tide"], ["raider"], [Vector2(-4, 0)], [Vector2(8, 6)])
	hero = box.hero()
	box.begin_plan()
	box.brain().use_point(box.card(hero, "tide_walk"), v(0, 0))
	box.after_submit = func() -> void: box.state(hero).call("set_resource", &"tide", 0, 1)
	await box.run_round()
	box.check(box.near(box.pos(hero), Vector2(-4, 0)), "walk without tide at execution does nothing")

	box.section("伤害在拍末统一结算，同拍互伤都生效")
	await box.start(["tide"], ["wolf"], [Vector2(-4, 0)], [Vector2(1.5, 0)])
	hero = box.hero()
	var wolf: Node3D = box.foe(0)
	wolf.set("current_health", 8)
	box.script_foe(0, func(brain: RefCounted) -> void: brain.use_dir(brain.card("wolf_pounce"), hero.global_position))
	var probe := {"requested": false, "hp_at_request": -1}
	(box.sys.get("resolver") as Node).connect("damage_requested", func(target: Node, _amount: int, _command: CardCommand) -> void:
		if target == wolf and not probe["requested"]:
			probe["requested"] = true
			probe["hp_at_request"] = box.hp(wolf)
	)
	box.begin_plan()
	box.brain().use_dir(box.card(hero, "tide_arrow"), v(1.5, 0))
	await box.run_round()
	box.check_eq(probe["hp_at_request"], 8, "health unchanged at the moment of the hit")
	box.check(not bool(wolf.call("is_alive")), "wolf dies at beat end")
	box.check_eq(box.hp(hero), 58 - 4, "its pounce in the same beat still lands")
	box.check(bool(box.manager.call("get_is_battle_ended")), "battle ends when one side is wiped out")

	box.section("阵亡者的场地物被清除；新战斗不继承状态")
	await box.start(["tide"], ["treant"], [Vector2(-4, 0)], [Vector2(2, 0)])
	hero = box.hero()
	var treant: Node3D = box.foe(0)
	box.script_foe(0, func(brain: RefCounted) -> void:
		brain.use_point(brain.card("treant_sapling"), v(6, 4))
		brain.use_attack(hero)
	)
	await box.idle_rounds(1)
	box.check_eq(box.objects("sapling").size(), 1, "sapling on the field")
	box.check_eq(box.hp(hero), 58 - 4, "treant's basic attack landed")
	treant.set("current_health", 5)
	box.begin_plan()
	box.brain().use_dir(box.card(hero, "tide_arrow"), v(2, 0))
	await box.run_round()
	box.check_eq(box.objects("sapling").size(), 0, "dead owner's sapling removed")
	var old_round: int = box.sys.get("round_index")
	await box.start(["tide"], ["treant"], [Vector2(-4, 0)], [Vector2(2, 0)])
	box.check(old_round > 1 and int(box.sys.get("round_index")) == 1, "new battle starts at round 1")
	box.check_eq((box.sys.get("objects") as Array).size(), 0, "no objects carried over")
	box.check_eq(box.hp(box.hero()), 58, "health reset")
	box.check_eq(box.resource(box.hero(), "tide"), 1, "resources reset")
	box.check(box.state(box.hero()).get("dots").is_empty(), "no statuses carried over")

	box.section("同职业双人：资源、钉、退标、钟带互不共享")
	await box.start(["weaver", "weaver"], ["raider"], [Vector2(-4, 1), Vector2(-4, -1)], [Vector2(8, 6)])
	var first: Node3D = box.hero(0)
	var second: Node3D = box.hero(1)
	box.begin_plan()
	box.brain(0).use_point(box.card(first, "weaver_web"), v(0, 3))
	box.brain(1).use_point(box.card(second, "weaver_web"), v(0, -3))
	await box.run_round()
	box.check_eq((box.sys.call("objects_of", first, &"pin") as Array).size(), 1, "first weaver owns one pin")
	box.check_eq((box.sys.call("objects_of", second, &"pin") as Array).size(), 1, "second weaver owns one pin")
	box.check((box.kit(first).call("thread_segment") as Array).is_empty(), "pins of two weavers do not form one thread")
	box.state(first).call("set_resource", &"thread", 2, 2)
	box.check_eq(box.resource(second, "thread"), 0, "thread ends are per hero")
	await box.start(["knell", "knell"], ["raider"], [Vector2(-4, 1), Vector2(-4, -1)], [Vector2(8, 6)])
	first = box.hero(0)
	second = box.hero(1)
	box.begin_plan()
	box.brain(0).use_aims(box.card(first, "knell_rune"), [box.point_aim(v(0, 4)), box.dir_aim(Vector3(1, 0, 0))] as Array[Dictionary])
	box.brain(1).use_aims(box.card(second, "knell_rune"), [box.point_aim(v(0, -4)), box.dir_aim(Vector3(1, 0, 0))] as Array[Dictionary])
	await box.run_round()
	box.check_eq(box.objects("ward_band").size(), 2, "each judge keeps an own band")
	box.check(bool(box.kit(first).call("in_band", v(0, 4))) and not bool(box.kit(first).call("in_band", v(0, -4))), "a judge only reads the own band")
	await box.start(["stalker", "tide"], ["raider"], [Vector2(-4, 1), Vector2(-4, -1)], [Vector2(8, 6)])
	first = box.hero(0)
	second = box.hero(1)
	box.begin_plan()
	box.brain(0).use_point(box.card(first, "stalker_step"), v(-4, 6))
	box.brain(1).use_point(box.card(second, "tide_walk"), v(-4, -4))
	await box.run_round()
	box.check_eq(box.resource(second, "tide"), 0, "tide spent by its owner only")
	box.check_eq((box.sys.call("objects_of", second, &"retreat_mark") as Array).size(), 0, "marks belong to the stalker who stepped")
	box.check_eq((box.sys.call("objects_of", first, &"retreat_mark") as Array).size(), 1, "stalker has the mark")

	box.section("AI 不读取玩家未公开计划（静态检查）")
	var forbidden := ["planning_controller", "PlanningController", "player_planning", "get_beat_commands", "get_predicted_origin"]
	var dir := DirAccess.open("res://scripts/combat/ai/brains")
	var files: Array[String] = ["res://scripts/combat/ai/unit_brain.gd", "res://scripts/combat/ai/unit_ai_controller.gd"]
	for file in dir.get_files():
		if file.ends_with(".gd"):
			files.append("res://scripts/combat/ai/brains/" + file)
	for path in files:
		var text := FileAccess.get_file_as_string(path)
		for word: String in forbidden:
			box.check(not text.contains(word), "%s must not reference %s" % [path.get_file(), word])

	await box.stop()
	print("RULE TESTS checks=%d failures=%d" % [box.checks, box.failures])
	quit(1 if box.failures > 0 else 0)

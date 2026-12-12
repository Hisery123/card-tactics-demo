extends SceneTree
## Minimal end-to-end check: one hero, one wolf, a few scripted rounds.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var box: RefCounted = load("res://tools/combat/combat_sandbox.gd").new(self)
	await box.start(["tide"], ["wolf"], [Vector2(-4, 0)], [Vector2(2, 0)])
	box.section("tide arrow hits wolf")
	var hero: Node3D = box.hero()
	var wolf: Node3D = box.foe()
	box.begin_plan()
	box.brain().use_dir(box.card(hero, "tide_arrow"), wolf.global_position)
	await box.run_round()
	box.check_eq(box.hp(wolf), 18 - 10, "wolf takes 10")
	print("SMOKE DUEL failures=%d checks=%d" % [box.failures, box.checks])
	await box.stop()
	quit(1 if box.failures > 0 else 0)

extends RefCounted
## Headless test harness for the forest trial battle.
##
## Builds a battle with fixed line-ups and positions, lets tests script both
## sides card by card (through the same command builder and planning rules the
## game uses) and steps the battle one round at a time.
##
## Loaded with load() by --script tests, so it must not name autoload-backed
## classes statically.

const BATTLE_SCENE := "res://scenes/combat/forest_trial_battle.tscn"
const SPEED := 10.0
const CATALOG := "res://resources/combat/forest_catalog.tres"

var tree: SceneTree
var battle: Node
var sys: Node
var manager: Node
var catalog: Resource
var failures: int = 0
var checks: int = 0
var label: String = ""
var _hero_brains: Array = []
## Optional probe called every physics frame while a round resolves.
var on_tick: Callable
## Optional hook run once after the heroes' cards were submitted and before
## the round starts (to change state between planning and execution).
var after_submit: Callable


func _init(scene_tree: SceneTree) -> void:
	tree = scene_tree
	catalog = load(CATALOG)
	# Godot scales the physics delta by time_scale, so the tick rate is raised
	# by the same factor: each tick still advances 1/60 s of game time and
	# projectiles cannot tunnel, while the battle runs 10x faster.
	Engine.time_scale = SPEED
	Engine.physics_ticks_per_second = int(60.0 * SPEED)
	Engine.max_physics_steps_per_frame = 60


## heroes / foes: unit ids. Positions are world XZ pairs (Vector2).
func start(heroes: Array, foes: Array, hero_at: Array = [], foe_at: Array = [], scripted_ai: bool = true) -> void:
	await stop()
	battle = (load(BATTLE_SCENE) as PackedScene).instantiate()
	var hero_ids: Array[StringName] = []
	for id: String in heroes:
		hero_ids.append(StringName(id))
	battle.set("hero_ids_override", hero_ids)
	var encounter: Resource = load("res://scripts/combat/encounter_definition.gd").new()
	var definitions: Array[CombatantDefinition] = []
	for id: String in foes:
		definitions.append(catalog.call("find_unit", StringName(id)))
	encounter.set("enemies", definitions)
	battle.set("encounter_override", encounter)
	battle.set("hero_positions_override", _positions(hero_at))
	battle.set("enemy_positions_override", _positions(foe_at))
	tree.root.add_child(battle)
	await tree.process_frame
	await tree.physics_frame
	await tree.physics_frame
	sys = battle.get_node("AbilitySystem")
	manager = battle.get_node("BattleManager25D")
	_hero_brains.clear()
	var brain_script: Script = load("res://scripts/combat/ai/unit_brain.gd")
	for unit: Node in manager.get("player_combatants"):
		var brain: RefCounted = brain_script.new()
		brain.set("unit", unit)
		brain.set("sys", sys)
		brain.set("state", sys.call("get_state", unit))
		brain.set("kit", sys.call("get_kit", unit))
		_hero_brains.append(brain)
	if scripted_ai:
		for ai: Node in manager.get("enemy_ai_controllers"):
			ai.set("scripted_plan", func(_brain: RefCounted) -> void: pass)
	# Let units settle on the ground.
	for index in range(6):
		await tree.physics_frame


func stop() -> void:
	if is_instance_valid(battle):
		battle.queue_free()
		await tree.process_frame
		await tree.process_frame
	battle = null


func _positions(pairs: Array) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for pair: Vector2 in pairs:
		result.append(Vector3(pair.x, 1.1, pair.y))
	return result


func hero(index: int = 0) -> Node3D:
	return (manager.get("player_combatants") as Array)[index]


func foe(index: int = 0) -> Node3D:
	return (manager.get("enemy_combatants") as Array)[index]


func foe_ai(index: int = 0) -> Node:
	return (manager.get("enemy_ai_controllers") as Array)[index]


func state(unit: Node) -> RefCounted:
	return sys.call("get_state", unit)


func kit(unit: Node) -> RefCounted:
	return sys.call("get_kit", unit)


func hp(unit: Node) -> int:
	return int(unit.call("get_current_hp"))


func pos(unit: Node3D) -> Vector2:
	return Vector2(unit.global_position.x, unit.global_position.z)


func at(x: float, z: float) -> Vector3:
	return Vector3(x, 1.1, z)


func cu(card_units: float) -> float:
	return card_units * 0.02


## Hero planning brain (UnitBrain helpers: use_dir, use_point, use_none ...).
## Commands queued on it are submitted by run_round.
func brain(index: int = 0) -> RefCounted:
	return _hero_brains[index]


func card(unit: Node, card_id: String) -> Resource:
	return state(unit).call("find_card", card_id)


## Scripts one enemy for the next rounds: func(brain) -> void.
func script_foe(index: int, plan: Callable) -> void:
	foe_ai(index).set("scripted_plan", plan)


func begin_plan() -> void:
	for brain_ref: RefCounted in _hero_brains:
		brain_ref.set("commands", [] as Array[CardCommand])
		brain_ref.set("cursor", (brain_ref.get("unit") as Node3D).global_position)


## Submits the hero brains' commands and resolves one round. Heroes without a
## command wait in place. Returns false when the round was rejected.
func run_round(max_seconds: float = 40.0) -> bool:
	var controllers: Array = manager.get("player_planning_controllers")
	for index in range(_hero_brains.size()):
		var brain_ref: RefCounted = _hero_brains[index]
		var unit: Node3D = brain_ref.get("unit")
		if not bool(unit.call("is_alive")):
			continue
		var controller: Node = controllers[index]
		controller.set("planning_caster", unit)
		controller.set("ability_system", sys)
		var commands: Array = brain_ref.get("commands")
		for command: CardCommand in commands:
			if not bool(controller.call("add_prepared_command", command)):
				check(false, "command rejected at submit: %s (%s)" % [
					command.card_data.display_name, controller.call("get_planning_rejection_reason", command.card_data),
				])
		if int(controller.call("get_planned_command_count")) == 0:
			var wait_card: CardData = state(unit).get("move_card")
			controller.call("add_prepared_command", AbilityCommands.move_command(wait_card, unit, unit.global_position, unit.global_position))
	if after_submit.is_valid():
		after_submit.call()
		after_submit = Callable()
	if not bool(manager.call("start_round")):
		begin_plan()
		return false
	var deadline := Time.get_ticks_msec() + int(max_seconds * 1000.0)
	while bool(manager.call("get_is_resolving")):
		await tree.physics_frame
		if on_tick.is_valid():
			on_tick.call()
		if Time.get_ticks_msec() > deadline:
			check(false, "round did not finish within %.0f s (deadlock?)" % max_seconds)
			return false
	begin_plan()
	return true


## Runs `count` rounds in which every hero waits.
func idle_rounds(count: int) -> void:
	for index in range(count):
		begin_plan()
		await run_round()


func objects(kind: String) -> Array:
	return sys.call("objects_of_kind", StringName(kind))


func resource(unit: Node, id: String) -> int:
	return int(state(unit).call("get_resource", StringName(id)))


func near(a: Vector2, b: Vector2, tolerance: float = 0.3) -> bool:
	return a.distance_to(b) <= tolerance


func dir_aim(direction: Vector3) -> Dictionary:
	return {"type": "direction", "direction": direction.normalized()}


func point_aim(point: Vector3) -> Dictionary:
	return {"type": "position", "point": point, "raw": point}


func check(condition: bool, message: String) -> bool:
	checks += 1
	if not condition:
		failures += 1
		print("  FAIL [%s] %s" % [label, message])
	return condition


func check_eq(actual: Variant, expected: Variant, message: String) -> bool:
	return check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func section(title: String) -> void:
	label = title
	print("- %s" % title)

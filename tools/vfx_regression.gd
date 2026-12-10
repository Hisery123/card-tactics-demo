extends SceneTree

var failures: int = 0
var hits: int = 0
var stages: Array[StringName] = []

func _initialize() -> void:
	call_deferred("run")

func check(value: bool, message: String) -> void:
	if not value:
		failures += 1
		push_error(message)
	else:
		print("PASS: ", message)

func run() -> void:
	var battle := load("res://scenes/battlefield_25d.tscn").instantiate() as Node3D
	root.add_child(battle)
	current_scene = battle
	await physics_frame
	var resolver := battle.get_node("CardEffectResolver3D") as CardEffectResolver3D
	var manager := battle.get_node("BattleManager25D") as BattleManager25D
	var vfx := battle.get_node("VFXManager") as BattleVFXManager
	var player := battle.get_node("Player3D") as Player25D
	var enemy := battle.get_node("Enemy3D") as Enemy25D
	for unit in [player, enemy, battle.get_node("Player3D2"), battle.get_node("EnemyRanged"), battle.get_node("EnemyController")]:
		unit.set_physics_process(false)
		unit.global_position = Vector3(50, 1.2, 50)
	resolver.set_physics_process(false)
	resolver.damage_requested.connect(func(_target: Node, _amount: int, _command: CardCommand) -> void: hits += 1)
	resolver.presentation_requested.connect(func(stage: StringName, _command: CardCommand, _target: Node3D, _origin: Vector3) -> void: stages.append(stage))
	player.global_position = Vector3(0, 1.2, 0)
	enemy.global_position = Vector3(8, 1.2, 0)
	var attack := CardCommand.create(load("res://cards/basic_attack.tres"), player, 0)
	attack.set_unit_target(enemy)
	attack.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	resolver.begin_beat()
	resolver.execute_command(attack)
	check(hits == 0 and stages.is_empty(), "Out-of-range lock produces no hit or VFX")
	enemy.global_position.x = 3.0
	resolver._check_locked_attacks()
	resolver._check_locked_attacks()
	check(hits == 1 and stages.count(&"impact") == 1, "Late entry triggers exactly once")
	check(enemy.current_health == 20, "Impact presentation does not apply early damage")
	resolver.end_beat()
	manager._apply_pending_damage()
	check(enemy.current_health == 14, "Damage remains aggregated at beat end")
	resolver.begin_beat()
	stages.clear()
	enemy.global_position.x = 9.0
	var miss := CardCommand.create(attack.card_data, player, 0)
	miss.set_unit_target(enemy)
	miss.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	resolver.execute_command(miss)
	resolver.end_beat()
	check(hits == 1 and stages.is_empty(), "Whole-beat miss has no false attack effects")
	enemy.global_position.x = 3
	resolver.begin_beat()
	var immediate := CardCommand.create(attack.card_data, player, 0)
	immediate.set_unit_target(enemy)
	immediate.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	resolver.execute_command(immediate)
	check(hits == 2, "Start-in-range attack still triggers immediately")
	resolver.end_beat()
	manager.pending_damage.clear()

	var volley_card := load("res://cards/volley.tres") as CardData
	var volley := CardCommand.create(volley_card, player, 0)
	volley.set_direction_target_3d(Vector3.RIGHT)
	resolver.begin_beat()
	resolver.execute_command(volley)
	check(resolver.active_projectiles.size() == 5, "Volley still launches five physical arrows")
	var first := resolver.active_projectiles[0]
	var second := resolver.active_projectiles[1]
	check(first.collision_shape.shape != second.collision_shape.shape, "Concurrent projectiles own independent collision shapes")
	await create_timer(1.2).timeout
	check(resolver.active_projectiles.is_empty(), "Projectiles complete and release resolver blockers")
	check(hits == 3, "Physical volley collision applies at most one hit to same target")
	check(is_equal_approx(enemy.current_move_speed_multiplier, 0.6), "Volley slow rule preserved")

	var flash := CardCommand.create(load("res://cards/flash.tres"), player, 0)
	flash.set_aim_intent_3d(player.global_position, Vector3(20, 1.2, 0))
	flash.set_position_target_3d(Vector3(20, 1.2, 0))
	resolver.execute_command(flash)
	check(is_equal_approx(player.global_position.x, 4.0), "Blink keeps execution-time range clamp")
	check(stages.has(&"blink_out") and stages.has(&"blink_in"), "Blink emits departure and arrival")
	for data in vfx.library.effects:
		vfx.spawn(data.id, Vector3(0, 1, 0))
	await create_timer(1.1).timeout
	check(vfx.get_child_count() == 0, "All effects and damage labels self-clean")
	for index in 150:
		vfx.spawn(&"hit_basic", Vector3.ZERO)
	check(vfx.get_child_count() == vfx.max_instances, "Concurrent effects respect hard budget")
	await create_timer(0.5).timeout
	check(vfx.get_child_count() == 0, "Burst stress leaves no orphan effects")
	# Transform regression: visual world positions must not be double-offset.
	battle.position = Vector3(100, 0, 100)
	var effect := vfx.spawn(&"hit_basic", Vector3(102, 1, 103))
	check(effect.global_position.is_equal_approx(Vector3(102, 1, 103)), "VFX supports translated embedded battlefield")
	var lanes := TargetingVisual.lanes(volley_card)
	check(lanes.get_surface_count() == 1, "Volley preview builds filled capsule lanes")
	await create_timer(0.5).timeout
	battle.queue_free()
	await process_frame
	print("VFX REGRESSION failures=", failures)
	quit(0 if failures == 0 else 1)

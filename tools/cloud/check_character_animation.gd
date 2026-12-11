extends SceneTree
## Checks the character animation system against the real battlefield scene:
## every unit has the seven states, locomotion follows the actor's existing
## state (idle / run / walk when slowed), one-shots return to locomotion, and
## death holds. It drives the same public methods combat already calls.
##   godot --headless --script res://tools/cloud/check_character_animation.gd

const STATES: Array[StringName] = [&"idle", &"walk", &"run", &"attack", &"cast", &"hit", &"death"]

var failures: int = 0


func expect(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		failures += 1
		printerr("FAIL: ", message)


func frames(count: int) -> void:
	for index in count:
		await physics_frame


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var battle := (load("res://scenes/battlefield_25d.tscn") as PackedScene).instantiate()
	root.add_child(battle)
	current_scene = battle
	await frames(5)
	expect(battle.get_node_or_null("CombatAnimationDirector") != null, "battlefield has an animation director")
	var units := ["Player3D", "Player3D2", "Enemy3D", "EnemyRanged", "EnemyController"]
	for unit_name: String in units:
		var visual = battle.get_node(unit_name).get_children().filter(func(node: Node) -> bool: return node.has_method("play_attack"))
		var ok: bool = not visual.is_empty()
		if ok:
			for state in STATES:
				ok = ok and visual[0].has_state(state)
		expect(ok, "%s has idle / walk / run / attack / cast / hit / death" % unit_name)
		expect(ok and visual[0].find_children("Gear_*", "BoneAttachment3D", true, false).size() >= 2, "%s wears its loadout gear" % unit_name)

	var hero: CharacterBody3D = battle.get_node("Player3D")
	var visual = hero.get_node("BardVisual3D")
	expect(visual.get_current_state() == &"idle", "standing unit idles")
	var speed_before: float = hero.move_speed
	hero.move_to_world_position(hero.global_position + Vector3(4, 0, 0))
	await frames(6)
	expect(visual.get_current_state() == &"run", "moving unit runs")
	hero.apply_beat_move_speed_multiplier(0.6)
	await frames(4)
	expect(visual.get_current_state() == &"walk", "slowed moving unit walks")
	hero.clear_beat_temporary_effects()
	await frames(4)
	expect(visual.get_current_state() == &"run", "unit runs again when the slow ends")
	while hero.is_moving:
		await physics_frame
	await frames(3)
	expect(visual.get_current_state() == &"idle", "unit idles after arriving")
	expect(is_equal_approx(hero.move_speed, speed_before), "animation did not change move speed")

	visual.play_attack()
	await frames(2)
	expect(visual.get_current_state() == &"attack", "attack animation plays")
	await create_timer(1.2).timeout
	expect(visual.get_current_state() == &"idle", "attack returns to idle on its own")
	visual.play_cast()
	await frames(2)
	expect(visual.get_current_state() == &"cast", "cast animation plays")
	await create_timer(1.4).timeout
	expect(visual.get_current_state() == &"idle", "cast returns to idle on its own")

	var enemy: CharacterBody3D = battle.get_node("Enemy3D")
	var enemy_visual = enemy.get_node("VisualRoot")
	var health_before: int = enemy.get_current_hp()
	enemy.take_damage(3)
	await frames(2)
	expect(enemy_visual.get_current_state() == &"hit", "damage plays the hit animation")
	expect(enemy.get_current_hp() == health_before - 3, "damage amount is unchanged")
	await create_timer(0.8).timeout
	expect(enemy_visual.get_current_state() == &"idle", "hit returns to idle on its own")
	enemy.take_damage(999)
	await frames(2)
	expect(enemy_visual.is_dead() and enemy_visual.get_current_state() == &"death", "death animation plays")
	expect(not enemy.visible and enemy_visual.is_visible_in_tree(), "the body stays visible after combat hides the unit")
	enemy_visual.play_attack()
	await frames(2)
	expect(enemy_visual.get_current_state() == &"death", "dead units ignore other actions")
	print("CHARACTER ANIMATION failures=%d" % failures)
	quit(1 if failures > 0 else 0)

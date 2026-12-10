extends SceneTree

func _initialize() -> void:
	call_deferred("run")

func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png("res://tmp/vfx_" + name + ".png")

func run() -> void:
	var battle := load("res://scenes/battlefield_25d.tscn").instantiate() as Node3D
	root.add_child(battle)
	current_scene = battle
	await create_timer(0.7).timeout
	battle.get_node("CameraRig").edge_scroll_enabled = false
	var vfx := battle.get_node("VFXManager") as BattleVFXManager
	var resolver := battle.get_node("CardEffectResolver3D") as CardEffectResolver3D
	var player := battle.get_node("Player3D") as Player25D
	var enemy := battle.get_node("Enemy3D") as Enemy25D
	player.global_position = Vector3(-2.0, 1.2, 1.0)
	enemy.global_position = Vector3(1.0, 1.2, 1.0)
	await create_timer(0.2).timeout
	var targeting := battle.get_node("TargetingController3D") as TargetingController3D
	targeting.set_process(false)
	var card := load("res://cards/volley.tres") as CardData
	targeting.begin_targeting(card, player)
	targeting._update_indicator_origin()
	targeting._draw_direction_line(Vector3.RIGHT, 13.0)
	var command := CardCommand.create(card, player, 0)
	command.set_direction_target_3d(Vector3.RIGHT)
	resolver.begin_beat()
	resolver.execute_command(command)
	await create_timer(0.11).timeout
	await capture("volley")
	await create_timer(1.0).timeout
	targeting.cancel_targeting()
	var attack := CardCommand.create(load("res://cards/basic_attack.tres"), player, 0)
	attack.set_unit_target(enemy)
	attack.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	resolver.execute_command(attack)
	await create_timer(0.07).timeout
	await capture("hit")
	await create_timer(0.6).timeout
	var ids: Array[StringName] = [&"heal_basic", &"buff_basic", &"debuff_basic", &"blink_out", &"blink_in"]
	var positions: Array[Vector3] = [Vector3(-4, 0, 0), Vector3(-1, 0, 0), Vector3(2, 0, 0), Vector3(-2, 0, 3), Vector3(1, 0, 3)]
	for index in ids.size():
		vfx.spawn(ids[index], vfx.ground_position(positions[index]))
	await create_timer(0.12).timeout
	await capture("utility")
	await create_timer(1).timeout
	battle.queue_free()
	await process_frame
	var gallery := load("res://scenes/vfx/vfx_gallery.tscn").instantiate() as Node3D
	root.add_child(gallery)
	current_scene = gallery
	await create_timer(0.1).timeout
	await capture("gallery")
	print("VFX CAPTURE COMPLETE")
	quit()

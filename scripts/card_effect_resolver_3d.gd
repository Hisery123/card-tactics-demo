class_name CardEffectResolver3D
extends Node


signal damage_requested(target: Node, amount: int, command: CardCommand)

var active_locked_attacks: Array[Dictionary] = []


func _physics_process(_delta: float) -> void:
	_check_locked_attacks()


func supports_command(command: CardCommand) -> bool:
	if command == null or command.card_data == null:
		return false
	return command.card_data.effect_type in [
		CardData.EffectType.MOVE,
		CardData.EffectType.LOCKED_ATTACK,
		CardData.EffectType.PROJECTILE,
	]


func begin_beat() -> void:
	active_locked_attacks.clear()


func execute_command(command: CardCommand) -> void:
	if not supports_command(command) or not is_instance_valid(command.caster):
		if command != null:
			command.cancel()
		return

	match command.card_data.effect_type:
		CardData.EffectType.MOVE:
			await _execute_move(command)
		CardData.EffectType.LOCKED_ATTACK:
			_execute_locked_attack(command)
		CardData.EffectType.PROJECTILE:
			await _execute_projectile(command)


func _execute_move(command: CardCommand) -> void:
	if (
		not command.has_target_position
		or command.spatial_mode != CardCommand.SpatialMode.SPACE_3D
		or not command.caster.has_method("execute_move_effect")
	):
		command.cancel()
		print("RESOLVER CANCEL MOVE %s" % command.get_display_name())
		return

	command.begin_resolving()
	var completed: bool = await command.caster.execute_move_effect(
		command.target_position_3d
	)
	if completed:
		command.resolve()
		print("RESOLVER COMPLETE MOVE %s" % command.get_display_name())
	else:
		command.cancel()
		print("RESOLVER CANCEL MOVE %s" % command.get_display_name())


func _execute_locked_attack(command: CardCommand) -> void:
	if not command.is_target_valid():
		command.cancel()
		return

	command.begin_resolving()
	active_locked_attacks.append({
		"command": command,
		"caster": command.caster,
		"target": command.target_unit,
		"range": CardSpatial3D.card_distance_to_world(
			command.card_data.range_distance
		),
		"damage": command.card_data.damage,
		"triggered": false,
	})
	_check_locked_attacks()


func _check_locked_attacks() -> void:
	for attack in active_locked_attacks:
		if bool(attack.get("triggered", false)):
			continue
		var caster: Node3D = attack.get("caster") as Node3D
		var target: Node3D = attack.get("target") as Node3D
		if not is_instance_valid(caster) or not is_instance_valid(target):
			continue
		var offset := Vector2(
			target.global_position.x - caster.global_position.x,
			target.global_position.z - caster.global_position.z
		)
		if offset.length() <= float(attack.get("range", 0.0)):
			attack["triggered"] = true
			damage_requested.emit(
				target,
				int(attack.get("damage", 0)),
				attack.get("command") as CardCommand
			)


func _execute_projectile(command: CardCommand) -> void:
	if (
		not command.has_direction
		or command.spatial_mode != CardCommand.SpatialMode.SPACE_3D
		or command.card_data.projectile_scene_3d == null
	):
		command.cancel()
		return

	var projectile = command.card_data.projectile_scene_3d.instantiate()
	if not projectile is Projectile3D:
		if projectile != null:
			projectile.queue_free()
		command.cancel()
		return

	command.begin_resolving()
	projectile.damage = command.card_data.damage
	projectile.speed = CardSpatial3D.card_speed_to_world(
		command.card_data.projectile_speed
	)
	projectile.max_distance = CardSpatial3D.card_distance_to_world(
		command.card_data.range_distance
	)
	projectile.width = CardSpatial3D.card_width_to_world(
		command.card_data.projectile_width
	)
	projectile.source = command.caster
	if command.caster.is_in_group("enemy_3d"):
		projectile.target_group = &"player_3d"
		projectile.collision_mask = 2
	else:
		projectile.target_group = &"enemy_3d"
		projectile.collision_mask = 4
	command.caster.get_parent().add_child(projectile)
	projectile.hit.connect(
		_on_projectile_hit.bind(command),
		CONNECT_ONE_SHOT
	)
	projectile.launch(
		command.caster.global_position,
		command.get_direction_3d()
	)
	await projectile.finished
	command.resolve()


func _on_projectile_hit(target: Node, command: CardCommand) -> void:
	damage_requested.emit(target, command.card_data.damage, command)


func end_beat() -> void:
	_check_locked_attacks()
	for attack in active_locked_attacks:
		var command: CardCommand = attack.get("command") as CardCommand
		if command != null and command.state == CardCommand.CommandState.RESOLVING:
			command.resolve()
	active_locked_attacks.clear()

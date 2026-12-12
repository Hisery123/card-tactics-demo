class_name CardEffectResolver3D
extends Node

const COMBATANT_TEAMS = preload("res://scripts/combatant_teams_3d.gd")


signal damage_requested(target: Node, amount: int, command: CardCommand)
signal active_blocking_effect_finished
signal presentation_requested(stage: StringName, command: CardCommand, target: Node3D, origin: Vector3)

var active_locked_attacks: Array[Dictionary] = []
var active_projectiles: Array[Projectile3D] = []
var projectile_counts_by_command: Dictionary = {}
var hit_targets_by_command: Dictionary = {}

## Optional class / enemy rules. Absent in legacy battles.
@onready var ability_system: AbilitySystem = get_node_or_null("../AbilitySystem") as AbilitySystem


func _physics_process(_delta: float) -> void:
	_check_locked_attacks()


func supports_command(command: CardCommand) -> bool:
	if command == null or command.card_data == null:
		return false
	if command.card_data.effect_type == CardData.EffectType.ABILITY:
		return ability_system != null and ability_system.supports(command)
	return command.card_data.effect_type in [
		CardData.EffectType.MOVE,
		CardData.EffectType.LOCKED_ATTACK,
		CardData.EffectType.PROJECTILE,
		CardData.EffectType.TELEPORT,
	]


func begin_beat() -> void:
	active_locked_attacks.clear()
	active_projectiles.clear()
	projectile_counts_by_command.clear()
	hit_targets_by_command.clear()


func execute_command(command: CardCommand) -> void:
	if not supports_command(command) or not is_instance_valid(command.caster):
		if command != null:
			command.cancel()
		return

	if ability_system != null:
		ability_system.notify_command_started(command)
	match command.card_data.effect_type:
		CardData.EffectType.ABILITY:
			await ability_system.execute(command)
		CardData.EffectType.MOVE:
			await _execute_move(command)
		CardData.EffectType.LOCKED_ATTACK:
			_execute_locked_attack(command)
		CardData.EffectType.PROJECTILE:
			await _execute_projectile(command)
		CardData.EffectType.TELEPORT:
			_execute_teleport(command)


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
	var execution_target := _get_execution_position_target(command)
	var completed: bool = await command.caster.execute_move_effect(
		execution_target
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
			var visual_command := attack.get("command") as CardCommand
			presentation_requested.emit(&"attack", visual_command, target, caster.global_position)
			presentation_requested.emit(&"impact", visual_command, target, target.global_position)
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

	command.begin_resolving()
	var launch_direction := (
		command.get_aim_direction_3d()
		if command.has_aim_intent_3d
		else command.get_flat_direction_3d()
	)
	presentation_requested.emit(&"cast", command, command.caster, command.caster.global_position)
	var projectile_count := maxi(command.card_data.projectile_count, 1)
	projectile_counts_by_command[command] = 0
	hit_targets_by_command[command] = []
	for index in range(projectile_count):
		var projectile = command.card_data.projectile_scene_3d.instantiate()
		if not projectile is Projectile3D:
			if projectile != null:
				projectile.queue_free()
			continue
		_configure_projectile(projectile, command)
		var spread_angle := _get_projectile_spread_angle(
			index,
			projectile_count,
			command.card_data.spread_angle_total
		)
		var projectile_direction := launch_direction.rotated(
			Vector3.UP,
			deg_to_rad(spread_angle)
		)
		command.caster.get_parent().add_child(projectile)
		active_projectiles.append(projectile)
		projectile_counts_by_command[command] = (
			int(projectile_counts_by_command[command]) + 1
		)
		projectile.hit.connect(
			_on_projectile_hit.bind(command),
			CONNECT_ONE_SHOT
		)
		projectile.finished.connect(
			_on_projectile_finished.bind(projectile, command),
			CONNECT_ONE_SHOT
		)
		projectile.launch(command.caster.global_position, projectile_direction)

	if int(projectile_counts_by_command.get(command, 0)) == 0:
		projectile_counts_by_command.erase(command)
		hit_targets_by_command.erase(command)
		command.cancel()
		return

	# 控制弹体完成前保持本方chain在当前Command；不打断对方已启动动作。
	if command.card_data.control_effect != CardData.ControlEffect.NONE:
		while projectile_counts_by_command.has(command):
			await active_blocking_effect_finished


func _configure_projectile(
	projectile: Projectile3D,
	command: CardCommand
) -> void:
	projectile.presentation_style = command.card_data.projectile_vfx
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
	projectile.source_team_id = int(command.caster.call("get_team_id"))
	if projectile.source_team_id == COMBATANT_TEAMS.ENEMY:
		projectile.collision_mask = 2
	else:
		projectile.collision_mask = 4


func _get_projectile_spread_angle(
	index: int,
	projectile_count: int,
	total_angle: float
) -> float:
	if projectile_count <= 1:
		return 0.0
	return -total_angle * 0.5 + total_angle * float(index) / float(
		projectile_count - 1
	)


func _on_projectile_hit(target: Node, command: CardCommand) -> void:
	# Every physical arrow gets contact feedback, even if this command has
	# already damaged the target. Damage and status deduplication stay below.
	presentation_requested.emit(&"projectile_contact", command, target as Node3D, (target as Node3D).global_position)
	var hit_targets: Array = hit_targets_by_command.get(command, [])
	if hit_targets.has(target):
		return
	hit_targets.append(target)
	hit_targets_by_command[command] = hit_targets
	presentation_requested.emit(&"impact_feedback", command, target as Node3D, (target as Node3D).global_position)
	if command.card_data.damage > 0:
		damage_requested.emit(target, command.card_data.damage, command)
	if (
		command.card_data.slow_move_multiplier < 1.0
		and target.has_method("apply_beat_move_speed_multiplier")
	):
		target.call(
			"apply_beat_move_speed_multiplier",
			command.card_data.slow_move_multiplier
		)
	if (
		command.card_data.control_effect
		== CardData.ControlEffect.SKIP_NEXT_COMMAND
		and target.has_method("add_skip_next_command")
	):
		if ability_system == null or not ability_system.try_block_skip(target, command.caster):
			target.call("add_skip_next_command", 1)


func _on_projectile_finished(
	projectile: Projectile3D,
	command: CardCommand
) -> void:
	active_projectiles.erase(projectile)
	var remaining := int(projectile_counts_by_command.get(command, 1)) - 1
	if remaining <= 0:
		projectile_counts_by_command.erase(command)
		hit_targets_by_command.erase(command)
		if command.state == CardCommand.CommandState.RESOLVING:
			command.resolve()
	else:
		projectile_counts_by_command[command] = remaining
	active_blocking_effect_finished.emit()


func _execute_teleport(command: CardCommand) -> void:
	if (
		not command.has_target_position
		or command.spatial_mode != CardCommand.SpatialMode.SPACE_3D
		or not command.caster.has_method("teleport_to_world_position")
	):
		command.cancel()
		return
	command.begin_resolving()
	presentation_requested.emit(&"blink_out", command, command.caster, command.caster.global_position)
	command.caster.teleport_to_world_position(
		_get_execution_position_target(command)
	)
	presentation_requested.emit(&"blink_in", command, command.caster, command.caster.global_position)
	command.resolve()


func _get_execution_position_target(command: CardCommand) -> Vector3:
	if (
		command.card_data.cast_target_policy
		!= CardData.CastTargetPolicy.POSITION_CLAMPED
		or not command.has_aim_intent_3d
	):
		return command.target_position_3d

	var execution_origin: Vector3 = command.caster.global_position
	var card_range := command.card_data.range_distance
	if command.card_data.move_distance > 0.0:
		card_range = command.card_data.move_distance
	var current_range := CardSpatial3D.card_distance_to_world(
		card_range
	)
	var execution_distance := minf(
		command.aim_requested_distance,
		current_range
	)
	return Vector3(
		execution_origin.x
			+ command.aim_direction_3d.x * execution_distance,
		execution_origin.y,
		execution_origin.z
			+ command.aim_direction_3d.z * execution_distance
	)


func wait_for_active_blocking_effects() -> void:
	while not active_projectiles.is_empty():
		await active_blocking_effect_finished


func end_beat() -> void:
	_check_locked_attacks()
	for attack in active_locked_attacks:
		var command: CardCommand = attack.get("command") as CardCommand
		if command != null and command.state == CardCommand.CommandState.RESOLVING:
			command.resolve()
	active_locked_attacks.clear()

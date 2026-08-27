class_name CardEffectResolver
extends Node


# CardEffectResolver只负责“解释CardData/CardCommand并选择如何执行”。
# 角色本身仍负责移动、生命值、攻击窗口等角色能力。
# 这样以后编辑器只需要生成数据和Command，而不用往Player里塞技能名。


func is_command_blocking(
	command: CardCommand
) -> bool:
	if command == null:
		return false

	if command.card_data == null:
		return false

	if not is_instance_valid(command.caster):
		return false

	match command.card_data.effect_type:
		CardData.EffectType.MOVE:
			if not command.has_target_position:
				return false

			var stopping_distance: float = 4.0

			if command.caster.has_method(
				"get_effect_stopping_distance"
			):
				stopping_distance = float(
					command.caster.get_effect_stopping_distance()
				)

			return (
				command.caster.global_position.distance_to(
					command.target_position
				)
				> stopping_distance
			)

		CardData.EffectType.PROJECTILE:
			# 弹体需要飞到命中或最大距离后，
			# 本行动拍才能判定该动作完成。
			return true

		CardData.EffectType.LOCKED_ATTACK:
			# 锁定攻击本身不阻塞行动拍，
			# 它会在整个行动拍内保持攻击窗口。
			return false

	return false


func execute_command(
	command: CardCommand
) -> void:
	if command == null:
		return

	if command.card_data == null:
		return

	if not is_instance_valid(command.caster):
		command.cancel()
		return

	command.begin_resolving()

	match command.card_data.effect_type:
		CardData.EffectType.MOVE:
			_execute_move(command)

		CardData.EffectType.LOCKED_ATTACK:
			_execute_locked_attack(command)

		CardData.EffectType.PROJECTILE:
			_execute_projectile(command)

		CardData.EffectType.HEAL:
			_execute_heal(command)

		CardData.EffectType.SHIELD:
			_execute_unsupported(
				command,
				"SHIELD"
			)

		CardData.EffectType.CUSTOM:
			_execute_custom(command)

		_:
			_execute_unsupported(
				command,
				"UNKNOWN"
			)


func finish_command(
	command: CardCommand
) -> void:
	if command == null:
		return

	if (
		command.state
		== CardCommand.CommandState.CANCELLED
	):
		return

	command.resolve()


# ------------------------------------------------------------
# MOVE
# ------------------------------------------------------------

func _execute_move(
	command: CardCommand
) -> void:
	if not command.has_target_position:
		notify_caster_finished(
			command.caster
		)
		return

	if command.caster.has_method(
		"begin_move_effect"
	):
		command.caster.begin_move_effect(
			command.target_position
		)
		return

	push_error(
		"施法者缺少 begin_move_effect()："
		+ command.get_display_name()
	)

	notify_caster_finished(
		command.caster
	)


# ------------------------------------------------------------
# LOCKED_ATTACK
# ------------------------------------------------------------

func _execute_locked_attack(
	command: CardCommand
) -> void:
	if not command.is_target_valid():
		return

	if command.caster.has_method(
		"begin_locked_attack_effect"
	):
		command.caster.begin_locked_attack_effect(
			command.target_unit,
			command.card_data.range_distance,
			command.card_data.damage
		)
		return

	push_error(
		"施法者缺少 begin_locked_attack_effect()："
		+ command.get_display_name()
	)


# ------------------------------------------------------------
# PROJECTILE
# ------------------------------------------------------------

func _execute_projectile(
	command: CardCommand
) -> void:
	var projectile_scene: PackedScene = (
		command.card_data.projectile_scene
	)

	if projectile_scene == null:
		push_error(
			"弹体卡没有设置Projectile Scene："
			+ command.get_display_name()
		)

		notify_caster_finished(
			command.caster
		)
		return

	var projectile = projectile_scene.instantiate()

	if projectile == null:
		notify_caster_finished(
			command.caster
		)
		return

	# 当前弹体底盘使用这三个通用字段。
	projectile.damage = command.card_data.damage
	projectile.speed = command.card_data.projectile_speed
	projectile.max_distance = (
		command.card_data.range_distance
	)

	var battlefield: Node = (
		command.caster.get_parent()
	)

	battlefield.add_child(projectile)

	var launch_direction: Vector2 = (
		command.direction
	)

	if not command.has_direction:
		launch_direction = Vector2.RIGHT

	projectile.launch(
		command.caster.global_position,
		launch_direction
	)

	await projectile.finished

	notify_caster_finished(
		command.caster
	)


# ------------------------------------------------------------
# HEAL
# 这已经是第一张完全不需要Player专门认识名称的通用效果。
# ------------------------------------------------------------

func _execute_heal(
	command: CardCommand
) -> void:
	var target: Node = command.caster

	if command.is_target_valid():
		target = command.target_unit

	if target.has_method("heal"):
		target.heal(
			command.card_data.healing
		)


# ------------------------------------------------------------
# CUSTOM
# 给未来可视化技能编辑器/高级脚本留下扩展入口。
# ------------------------------------------------------------

func _execute_custom(
	command: CardCommand
) -> void:
	var custom_script: Script = (
		command.card_data.custom_effect_script
	)

	if custom_script == null:
		_execute_unsupported(
			command,
			"CUSTOM"
		)
		return

	var custom_effect = custom_script.new()

	if custom_effect == null:
		_execute_unsupported(
			command,
			"CUSTOM"
		)
		return

	if not custom_effect.has_method("execute"):
		push_error(
			"Custom Effect必须提供 execute(command, resolver) 方法。"
		)
		return

	custom_effect.execute(
		command,
		self
	)


func _execute_unsupported(
	command: CardCommand,
	effect_name: String
) -> void:
	push_warning(
		"尚未实现CardEffect："
		+ effect_name
		+ " / "
		+ command.get_display_name()
	)


func notify_caster_finished(
	caster: Node
) -> void:
	if not is_instance_valid(caster):
		return

	if caster.has_method(
		"notify_effect_finished"
	):
		caster.notify_effect_finished()

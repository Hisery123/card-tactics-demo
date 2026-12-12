extends UnitKit
## 野狼：撕咬流血，飞扑近身。


func on_basic_attack_hit(target: CombatUnit3D, _command: CardCommand) -> void:
	sys.apply_dot(target, &"bleed", "流血", int(KP("bleed_damage", 1)), int(KP("bleed_ticks", 2)), unit)


func cast_wolf_pounce(command: CardCommand) -> void:
	var card := command.card_data
	var destination := origin() + aim_dir(command) * W(card.range_distance)
	sys.flash_shapes([line_shape(card, origin(), aim_dir(command))], Color(1.0, 0.4, 0.3), 0.3)
	var victim := await sys.dash(unit, destination, card.projectile_speed, shot_width(card))
	if victim == null:
		sys.message(unit, "%s 落空" % card.display_name, &"miss")
		return
	strike(victim, card.damage, command)
	sys.apply_slow(victim, float(P(card, "slow", 20.0)))

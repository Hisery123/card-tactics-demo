extends UnitKit
## 狼王：召唤狼群，光环让狼群更快并在拍末回复。

const PACK_IDS: Array[StringName] = [&"wolf", &"wolf_king"]


func pack_in_aura() -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	var radius := W(float(KP("aura_radius", 400.0)))
	for ally in sys.allies_of(unit):
		if ally.definition == null or not PACK_IDS.has(ally.definition.unit_id):
			continue
		if CombatGeometry.flat_distance(origin(), ally.global_position) <= radius:
			result.append(ally)
	return result


func own_wolves() -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	for wolf: CombatUnit3D in state.battle_flags.get("wolves", []):
		if is_instance_valid(wolf) and wolf.is_alive():
			result.append(wolf)
	return result


func on_round_start() -> void:
	# 行进速度加成与最强减速分开计算；同类光环取最高，不提高移动上限。
	var bonus := 1.0 + float(KP("aura_speed_percent", 8.0)) / 100.0
	for ally in pack_in_aura():
		ally.move_speed_bonus_multiplier = maxf(ally.move_speed_bonus_multiplier, bonus)


func on_beat_end_after_damage() -> void:
	for ally in pack_in_aura():
		var ally_state := sys.get_state(ally)
		if ally_state.round_flags.has("wild_heart_healed"):
			continue
		ally_state.round_flags["wild_heart_healed"] = true
		sys.heal(ally, int(KP("aura_heal", 1)))


func plan_rejection(card: CardData, _planned: Array[CardCommand]) -> String:
	if handler_of(card) == "king_summon" and own_wolves().size() >= int(P(card, "max_wolves", 2)):
		return "狼群已满。"
	return ""


func cast_king_summon(command: CardCommand) -> void:
	var card := command.card_data
	var wolf_definition := KP("wolf_definition", null) as CombatantDefinition
	var wolves := own_wolves()
	var missing := int(P(card, "max_wolves", 2)) - wolves.size()
	if wolf_definition == null or missing <= 0:
		fizzle(command, "狼群已满")
		return
	var facing := aim_dir(command)
	if facing.length() <= 0.001:
		facing = Vector3.LEFT
	for index in range(mini(missing, int(P(card, "count", 2)))):
		var angle := 90.0 if index % 2 == 0 else -90.0
		var spot := origin() + CombatGeometry.rotate_flat(facing, angle) * W(card.range_distance) * 0.8
		var wolf := sys.summon(wolf_definition, spot, unit)
		if wolf != null:
			wolves.append(wolf)
			sys.message(wolf, "狼嚎应召", &"gain")
	state.battle_flags["wolves"] = wolves


func cast_king_rend(command: CardCommand) -> void:
	var card := command.card_data
	var direction := aim_dir(command)
	await sys.windup([cone_shape(card, origin(), direction)], float(P(card, "windup", 0.3)))
	var targets := sys.units_in(cone_shape(card, origin(), direction), sys.enemies_of(unit))
	for target in targets:
		strike(target, card.damage, command)
		sys.apply_dot(target, &"bleed", "流血", int(P(card, "bleed_damage", 1)), int(P(card, "bleed_ticks", 2)), unit)
		sys.apply_slow(target, float(P(card, "slow", 20.0)))
	if targets.is_empty():
		sys.message(unit, "%s 落空" % card.display_name, &"miss")


func status_entries() -> Array[Dictionary]:
	return [{"id": &"wild_heart", "label": "野性之心", "text": "光环", "tooltip": "野性之心：范围内狼群拍末回复并加速。"}]

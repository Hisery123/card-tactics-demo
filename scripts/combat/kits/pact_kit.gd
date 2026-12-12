extends UnitKit
## 魔契弩手：攒魔能，满格齐射，齐射后停供一轮。

const CHARGE := &"charge"


func setup() -> void:
	state.set_resource(CHARGE, int(KP("charge_start", 2)), charge_max())


func charge_max() -> int:
	return int(KP("charge_max", 3))


func is_no_supply_round() -> bool:
	return int(state.battle_flags.get("no_supply_round", -1)) == sys.round_index


func plan_rejection(card: CardData, _planned: Array[CardCommand]) -> String:
	if handler_of(card) == "pact_volley":
		if is_no_supply_round():
			return "停供轮无法齐射。"
		if state.get_resource(CHARGE) < 1:
			return "魔能不足：至少需要一格。"
	return ""


func card_note(card: CardData) -> String:
	if handler_of(card) == "pact_volley" and is_no_supply_round():
		return "停供"
	return ""


func cast_pact_burst(command: CardCommand) -> void:
	var card := command.card_data
	var full := state.get_resource(CHARGE) >= charge_max()
	var amount := card.damage + (int(P(card, "full_bonus", 2)) if full else 0)
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, amount, command, info)
		_gain_charge()
	)


func cast_pact_bolt(command: CardCommand) -> void:
	var card := command.card_data
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage, command, info)
		_gain_charge()
	)


func cast_pact_farcast(_command: CardCommand) -> void:
	state.beat_flags["farcast"] = true
	sys.message(unit, "远距魔咒", &"gain")


func cast_pact_volley(command: CardCommand) -> void:
	var card := command.card_data
	var charge := state.get_resource(CHARGE)
	if charge < 1 or is_no_supply_round():
		fizzle(command, "魔能不足" if charge < 1 else "停供")
		return
	state.set_resource(CHARGE, 0, charge_max())
	state.battle_flags["no_supply_round"] = sys.round_index + 1
	var farcast := bool(state.beat_flags.get("farcast", false))
	state.beat_flags.erase("farcast")
	var direction := aim_dir(command)
	var side := Vector3(-direction.z, 0.0, direction.x) * W(float(P(card, "spacing", 70.0)))
	var centre_damage := card.damage + int(P(card, "damage_per_charge", 4)) * charge
	var centre_range := card.range_distance
	if farcast:
		centre_damage += int(P(card, "farcast_damage", 4))
		centre_range += float(P(card, "farcast_range", 200.0))
	# 同一敌人只吃最高一线：记录已造成的量，只补差额。
	var dealt := {}
	var apply := func(target: CombatUnit3D, amount: int, info: Dictionary) -> void:
		var previous := int(dealt.get(target, 0))
		if amount > previous:
			dealt[target] = amount
			hit(target, amount - previous, command, info)
	shoot(command, direction, {"range": centre_range}, func(target: CombatUnit3D, info: Dictionary) -> void:
		apply.call(target, centre_damage, info)
	)
	if not farcast:
		for wing: float in [-1.0, 1.0]:
			shoot(command, direction, {"quiet_miss": true}, func(target: CombatUnit3D, info: Dictionary) -> void:
				apply.call(target, int(P(card, "wing_damage", 4)), info)
			, origin() + side * wing)


func cast_pact_shield(command: CardCommand) -> void:
	state.beat_flags["shield_dir"] = aim_dir(command)
	state.beat_flags["shield_card"] = command.card_data
	sys.flash_shapes(
		[CombatGeometry.cone(origin(), aim_dir(command), 1.6, float(P(command.card_data, "angle", 90.0)))],
		Color(0.5, 0.7, 1.0), sys.beat_seconds
	)


func cast_pact_split(command: CardCommand) -> void:
	var card := command.card_data
	var second: Vector3 = command.extra_data.get("aim2_direction", aim_dir(command))
	for direction: Vector3 in [aim_dir(command), second]:
		shoot(command, direction, {"quiet_miss": true}, func(target: CombatUnit3D, info: Dictionary) -> void:
			hit(target, card.damage, command, info)
			_gain_charge()
		)


func modify_incoming(amount: int, _source: Node, tags: Dictionary) -> int:
	if not state.beat_flags.has("shield_dir") or not bool(tags.get("direct_shot", false)):
		return amount
	var card: CardData = state.beat_flags["shield_card"]
	var facing: Vector3 = state.beat_flags["shield_dir"]
	var incoming: Vector3 = -(tags.get("direction", Vector3.ZERO) as Vector3)
	if incoming.length() <= 0.001:
		return amount
	if rad_to_deg(facing.angle_to(incoming)) > float(P(card, "angle", 90.0)) * 0.5 + 0.5:
		return amount
	state.beat_flags.erase("shield_dir")
	sys.message(unit, "反应护盾", &"shield")
	return maxi(amount - int(P(card, "reduction", 6)), 0)


func _gain_charge() -> void:
	# 每轮首次非齐射专属攻击命中补一格；停供轮不补。
	if state.round_flags.has("charge_gained") or is_no_supply_round():
		return
	state.round_flags["charge_gained"] = true
	if state.get_resource(CHARGE) < charge_max():
		state.set_resource(CHARGE, state.get_resource(CHARGE) + 1, charge_max())
		sys.message(unit, "魔能 +1", &"gain")


func preview_pact_volley(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	if direction.length() <= 0.001:
		return []
	var farcast := (aim.get("planned_ids", []) as Array).has("pact_farcast")
	var shapes := [line_shape(card, from, direction, card.range_distance + (float(P(card, "farcast_range", 200.0)) if farcast else 0.0))]
	if not farcast:
		var side := Vector3(-direction.z, 0.0, direction.x) * W(float(P(card, "spacing", 70.0)))
		shapes.append(line_shape(card, from + side, direction))
		shapes.append(line_shape(card, from - side, direction))
	return shapes


func preview_pact_shield(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	return [] if direction.length() <= 0.001 else [CombatGeometry.cone(from, direction, 1.6, float(P(card, "angle", 90.0)))]


func preview_pact_split(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var shapes := []
	for key: String in ["direction", "direction2"]:
		var direction: Vector3 = aim.get(key, Vector3.ZERO)
		if direction.length() > 0.001:
			shapes.append(line_shape(card, from, direction))
	return shapes


func resource_text() -> String:
	var text := "魔能 %d/%d" % [state.get_resource(CHARGE), charge_max()]
	return text + "·停供" if is_no_supply_round() else text


func status_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state.beat_flags.has("shield_dir"):
		result.append({"id": &"react_shield", "label": "护盾", "text": "护盾", "tooltip": "反应护盾：本拍首个来自该方向的直射减伤。"})
	if bool(state.beat_flags.get("farcast", false)):
		result.append({"id": &"farcast", "label": "远距", "text": "远距", "tooltip": "本拍下一次齐射取消两翼，射程与伤害提高。"})
	return result

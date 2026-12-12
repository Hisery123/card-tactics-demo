extends UnitKit
## 海潮游侠：潮力换位移，位移强化下一发射击。

const TIDE := &"tide"


func setup() -> void:
	state.set_resource(TIDE, int(KP("tide_start", 1)), tide_max())


func tide_max() -> int:
	return int(KP("tide_max", 1))


func plan_rejection(card: CardData, _planned: Array[CardCommand]) -> String:
	if handler_of(card) == "tide_walk" and state.get_resource(TIDE) < int(P(card, "tide_cost", 1)):
		return "潮力不足：专属射击命中后才会回潮。"
	return ""


func cast_tide_walk(command: CardCommand) -> void:
	var card := command.card_data
	var cost := int(P(card, "tide_cost", 1))
	if state.get_resource(TIDE) < cost:
		fizzle(command, "潮力不足")
		return
	state.set_resource(TIDE, state.get_resource(TIDE) - cost, tide_max())
	await sys.move_unit(unit, relative_point(command, card.move_distance), float(P(card, "speed", 0.0)))
	state.beat_flags["empowered"] = true
	sys.message(unit, "潮涌强化", &"gain")


func cast_tide_arrow(command: CardCommand) -> void:
	var card := command.card_data
	var empowered := _take_empower()
	var spec := {"width": float(P(card, "empowered_width", 100.0))} if empowered else {}
	shoot(command, aim_dir(command), spec, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage + (_bonus() if empowered else 0), command, info)
		_on_exclusive_hit()
	)


func cast_tide_rain(command: CardCommand) -> void:
	var card := command.card_data
	var empowered := _take_empower()
	var direction := aim_dir(command)
	await sys.windup([cone_shape(card, origin(), direction)], float(P(card, "windup", 0.25)), Color(0.4, 0.8, 1.0))
	var targets := sys.units_in(cone_shape(card, origin(), direction), sys.enemies_of(unit))
	var closest := sys.nearest(origin(), targets)
	for target in targets:
		var bonus := _bonus() if empowered and target == closest else 0
		strike(target, card.damage + bonus, command, {"direct_shot": true, "direction": direction, "shot_origin": origin()})
	if targets.is_empty():
		sys.message(unit, "%s 落空" % card.display_name, &"miss")
	else:
		_on_exclusive_hit()


func cast_tide_counter(command: CardCommand) -> void:
	var card := command.card_data
	var empowered := _take_empower()
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage + (_bonus() if empowered else 0), command, info)
		# 只削弱正在向自己逼近的目标。
		var approach := CombatGeometry.flat_direction(target.global_position, origin())
		if target.get_move_direction().dot(approach) > 0.2:
			target.reduce_remaining_move(W(float(P(card, "move_cut", 100.0))))
			sys.message(target, "逆流", &"status")
		_on_exclusive_hit()
	)


func cast_tide_spin(command: CardCommand) -> void:
	var card := command.card_data
	await sys.move_unit(unit, relative_point(command, card.move_distance))
	var direction: Vector3 = command.extra_data.get("aim2_direction", aim_dir(command))
	var empowered := _take_empower()
	sys.resolver.presentation_requested.emit(&"cast", command, unit, origin())
	shoot(command, direction, {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage + (_bonus() if empowered else 0), command, info)
		_on_exclusive_hit()
	)


func predict_tide_spin(card: CardData, from: Vector3, aim: Dictionary) -> Variant:
	if not aim.has("point"):
		return null
	return CombatGeometry.clamp_point(from, aim["point"], W(card.move_distance))


func preview_tide_spin(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var shapes := []
	if not aim.has("point"):
		return shapes
	var stop: Vector3 = predict_tide_spin(card, from, aim)
	shapes.append(CombatGeometry.circle(stop, 0.4))
	var direction: Vector3 = aim.get("direction2", Vector3.ZERO)
	if direction.length() > 0.001:
		shapes.append(line_shape(card, stop, direction))
	return shapes


func preview_tide_arrow(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	if direction.length() <= 0.001:
		return []
	var width := float(P(card, "empowered_width", 100.0)) if (aim.get("planned_ids", []) as Array).has("tide_walk") else -1.0
	return [line_shape(card, from, direction, -1.0, width)]


func _bonus() -> int:
	return int(KP("empower_bonus", 4))


func _take_empower() -> bool:
	if not bool(state.beat_flags.get("empowered", false)):
		return false
	state.beat_flags.erase("empowered")
	return true


func _on_exclusive_hit() -> void:
	if state.round_flags.has("tide_gained"):
		return
	state.round_flags["tide_gained"] = true
	if state.get_resource(TIDE) < tide_max():
		state.set_resource(TIDE, state.get_resource(TIDE) + 1, tide_max())
		sys.message(unit, "潮力 +1", &"gain")


func resource_text() -> String:
	return "潮力 %d/%d" % [state.get_resource(TIDE), tide_max()]


func status_entries() -> Array[Dictionary]:
	if bool(state.beat_flags.get("empowered", false)):
		return [{"id": &"tide_empower", "label": "潮涌", "text": "潮涌", "tooltip": "本拍下一发专属射击伤害提高。"}]
	return []

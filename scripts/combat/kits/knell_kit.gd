extends UnitKit
## 丧钟审判官：布下钟带，等敌人在带内起手。

const BAND := &"ward_band"
const BAND_COLOR := Color(1.0, 0.82, 0.35)


func band() -> BattlefieldObject:
	var own := sys.objects_of(unit, BAND)
	return null if own.is_empty() else own[0]


func band_shape(object: BattlefieldObject) -> Dictionary:
	return CombatGeometry.centered_rect(
		object.global_position, object.data["axis"], float(object.data["length"]), float(object.data["width"])
	)


func in_band(point: Vector3) -> bool:
	var object := band()
	return object != null and CombatGeometry.contains(band_shape(object), point)


func cast_knell_rune(command: CardCommand) -> void:
	var card := command.card_data
	var point := absolute_point(command, card.range_distance)
	var axis: Vector3 = command.extra_data.get("aim2_direction", aim_dir(command))
	var old := band()
	if old != null:
		sys.remove_object(old)
	var placed := sys.spawn_object(BAND, unit, point, expires_next_round(), {
		"axis": CombatGeometry.flat(axis).normalized(),
		"length": W(float(P(card, "band_length", 500.0))),
		"width": W(float(P(card, "band_width", 200.0))),
	})
	_decorate(placed)


func cast_knell_toll(command: CardCommand) -> void:
	state.beat_flags["armed"] = command
	sys.message(unit, "丧钟待鸣", &"gain")


func on_offensive_action_started(actor: CombatUnit3D, _command: CardCommand, start: Vector3) -> void:
	if not state.beat_flags.has("armed") or actor.get_team_id() == unit.get_team_id():
		return
	if not in_band(start):
		return
	var toll: CardCommand = state.beat_flags["armed"]
	# 只响应一次。
	state.beat_flags.erase("armed")
	var card := toll.card_data
	var area := CombatGeometry.circle(start, W(float(P(card, "radius", 100.0))))
	sys.track(func() -> void:
		await sys.windup([area], float(P(card, "delay", 0.2)), BAND_COLOR)
		for enemy in sys.units_in(area, sys.enemies_of(unit)):
			strike(enemy, card.damage, toll)
	)


func cast_knell_shift(command: CardCommand) -> void:
	var card := command.card_data
	var placed := band()
	if placed == null:
		fizzle(command, "没有钟带")
		return
	if CombatGeometry.flat_distance(origin(), placed.global_position) > W(card.range_distance) + 0.01:
		fizzle(command, "钟带太远")
		return
	placed.global_position += _shift_offset(card, placed, aim_dir(command))


func cast_knell_shatter(command: CardCommand) -> void:
	var card := command.card_data
	var placed := band()
	if placed == null:
		fizzle(command, "没有钟带")
		return
	if CombatGeometry.flat_distance(origin(), placed.global_position) > W(card.range_distance) + 0.01:
		fizzle(command, "钟带太远")
		return
	var area := band_shape(placed)
	sys.remove_object(placed)
	await sys.windup([area], float(P(card, "delay", 0.15)), Color(1.0, 0.5, 0.3))
	var targets := sys.units_in(area, sys.enemies_of(unit))
	for enemy in targets:
		strike(enemy, card.damage, command)
	if targets.is_empty():
		sys.message(unit, "%s 落空" % card.display_name, &"miss")


func cast_knell_silence(_command: CardCommand) -> void:
	state.round_flags["silence"] = true
	sys.message(unit, "沉默术", &"shield")


func blocks_skip(source: Node) -> bool:
	if not bool(state.round_flags.get("silence", false)):
		return false
	if not is_instance_valid(source) or not in_band((source as Node3D).global_position):
		return false
	state.round_flags.erase("silence")
	return true


func cast_knell_whisper(command: CardCommand) -> void:
	var card := command.card_data
	# 钟带以出手时为准（之后撤带不追溯），目标位置以命中时为准。
	var placed := band()
	var area := band_shape(placed) if placed != null else {}
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		var inside := not area.is_empty() and CombatGeometry.contains(area, target.global_position)
		var bonus := int(P(card, "band_bonus", 2)) if inside else 0
		hit(target, card.damage + bonus, command, info)
	)


func _shift_offset(card: CardData, placed: BattlefieldObject, direction: Vector3) -> Vector3:
	var axis: Vector3 = placed.data["axis"]
	var normal := Vector3(-axis.z, 0.0, axis.x)
	var side := 1.0 if normal.dot(direction) >= 0.0 else -1.0
	return normal * side * W(card.move_distance)


func _decorate(placed: BattlefieldObject) -> void:
	var local := CombatGeometry.centered_rect(
		Vector3.ZERO, placed.data["axis"], float(placed.data["length"]), float(placed.data["width"])
	)
	placed.set_visuals([object_visual(local, BAND_COLOR, 0.14)], "钟带", BAND_COLOR)


func preview_knell_rune(card: CardData, _from: Vector3, aim: Dictionary) -> Array:
	if not aim.has("point"):
		return []
	var axis: Vector3 = aim.get("direction2", aim.get("direction", Vector3.RIGHT))
	if axis.length() <= 0.001:
		axis = Vector3.RIGHT
	return [CombatGeometry.centered_rect(
		aim["point"], axis, W(float(P(card, "band_length", 500.0))), W(float(P(card, "band_width", 200.0)))
	)]


func preview_knell_shift(card: CardData, _from: Vector3, aim: Dictionary) -> Array:
	var placed := band()
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	if placed == null or direction.length() <= 0.001:
		return []
	return [CombatGeometry.centered_rect(
		placed.global_position + _shift_offset(card, placed, direction),
		placed.data["axis"], float(placed.data["length"]), float(placed.data["width"])
	)]


func preview_knell_shatter(_card: CardData, _from: Vector3, _aim: Dictionary) -> Array:
	var placed := band()
	return [] if placed == null else [band_shape(placed)]


func preview_knell_toll(_card: CardData, _from: Vector3, _aim: Dictionary) -> Array:
	return preview_knell_shatter(_card, _from, _aim)


func card_note(card: CardData) -> String:
	if handler_of(card) in ["knell_shift", "knell_shatter", "knell_toll", "knell_silence"] and band() == null:
		return "需钟带"
	return ""


func status_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if state.beat_flags.has("armed"):
		result.append({"id": &"armed", "label": "待鸣", "text": "丧钟待鸣", "tooltip": "钟带内首个起手攻击或控制的敌人将被丧钟击中。"})
	if bool(state.round_flags.get("silence", false)):
		result.append({"id": &"silence", "label": "沉默术", "text": "沉默术", "tooltip": "免疫一次来自钟带内敌人的跳过行动控制。"})
	return result

extends UnitKit
## 幽域追猎者：侧移留下退标，借切向伏击或沿退标回射。

const MARK := &"retreat_mark"
const MARK_COLOR := Color(0.72, 0.55, 1.0)


func mark() -> BattlefieldObject:
	var own := sys.objects_of(unit, MARK)
	return null if own.is_empty() else own[0]


func cast_stalker_step(command: CardCommand) -> void:
	var card := command.card_data
	var start := origin()
	var old := mark()
	if old != null:
		sys.remove_object(old)
	var placed := sys.spawn_object(MARK, unit, start, expires_next_round())
	placed.set_visuals(
		[object_visual(CombatGeometry.circle(Vector3.ZERO, 0.35), MARK_COLOR, 0.45)], "退标", MARK_COLOR
	)
	await sys.move_unit(unit, relative_point(command, card.move_distance, float(P(card, "min_move", 100.0))))
	var moved := CombatGeometry.flat(origin() - start)
	if moved.length() > 0.05:
		# 切向只在本拍有效。
		state.beat_flags["tangent"] = moved.normalized()


func cast_stalker_ambush(command: CardCommand) -> void:
	var card := command.card_data
	var placed := mark()
	if placed == null:
		fizzle(command, "没有退标")
		return
	sys.remove_object(placed)
	var direction := aim_dir(command)
	var tangent: Vector3 = state.beat_flags.get("tangent", Vector3.ZERO)
	var flanking := false
	if tangent.length() > 0.001:
		var angle := rad_to_deg(tangent.angle_to(direction))
		flanking = angle >= float(P(card, "angle_min", 60.0)) - 0.01 and angle <= float(P(card, "angle_max", 120.0)) + 0.01
	shoot(command, direction, {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		# 命中距离取发射点到目标中心的实际距离。
		var close := CombatGeometry.flat_distance(info["origin"], target.global_position) <= W(float(P(card, "ambush_distance", 400.0))) + 0.01
		var ambush := flanking and close
		hit(target, int(P(card, "ambush_damage", 22)) if ambush else card.damage, command, info)
		if ambush:
			sys.message(target, "伏击！", &"gain")
	)


func cast_stalker_return(command: CardCommand) -> void:
	var card := command.card_data
	var placed := mark()
	if placed == null:
		fizzle(command, "没有退标")
		return
	if CombatGeometry.flat_distance(origin(), placed.global_position) > W(card.range_distance) + 0.01:
		fizzle(command, "退标太远")
		return
	var destination := placed.global_position
	sys.remove_object(placed)
	sys.resolver.presentation_requested.emit(&"blink_out", command, unit, origin())
	unit.teleport_to_world_position(destination)
	sys.resolver.presentation_requested.emit(&"blink_in", command, unit, origin())


func cast_stalker_echo(command: CardCommand) -> void:
	var card := command.card_data
	var placed := mark()
	if placed == null:
		fizzle(command, "没有退标")
		return
	var from := placed.global_position
	var distance := CombatGeometry.flat_distance(from, origin())
	if distance > W(card.range_distance) + 0.01:
		fizzle(command, "退标太远")
		return
	sys.remove_object(placed)
	if distance <= 0.2:
		sys.message(unit, "%s 落空" % card.display_name, &"miss")
		return
	from.y = origin().y
	shoot(command, CombatGeometry.flat_direction(from, origin()), {
		"range": distance / CardSpatial3D.CARD_UNITS_TO_WORLD, "pierce": true,
	}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage, command, info)
	, from)


func predict_stalker_return(_card: CardData, from: Vector3, _aim: Dictionary) -> Variant:
	var placed := mark()
	return from if placed == null else placed.global_position


func preview_stalker_return(card: CardData, _from: Vector3, _aim: Dictionary) -> Array:
	var placed := mark()
	return [] if placed == null else [CombatGeometry.circle(placed.global_position, 0.5)]


func preview_stalker_echo(card: CardData, from: Vector3, _aim: Dictionary) -> Array:
	var placed := mark()
	if placed == null:
		return []
	var start := placed.global_position
	return [CombatGeometry.rect(
		start, CombatGeometry.flat_direction(start, from),
		CombatGeometry.flat_distance(start, from), W(shot_width(card))
	)]


func preview_stalker_ambush(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	if direction.length() <= 0.001:
		return []
	return [
		line_shape(card, from, direction),
		line_shape(card, from, direction, float(P(card, "ambush_distance", 400.0)), shot_width(card) + 30.0),
	]


func card_note(card: CardData) -> String:
	if handler_of(card) in ["stalker_ambush", "stalker_return", "stalker_echo"] and mark() == null:
		return "需退标"
	return ""


func status_entries() -> Array[Dictionary]:
	if state.beat_flags.has("tangent"):
		return [{"id": &"tangent", "label": "切向", "text": "切向", "tooltip": "本拍伏击突袭可按切向夹角强化。"}]
	return []

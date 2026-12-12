extends UnitKit
## 织网游侠：钉线、穿线回收线头。

const PIN := &"pin"
const THREAD := &"thread"
const PIN_COLOR := Color(0.75, 0.95, 0.55)

var _thread_visual: Node3D


func max_threads() -> int:
	return int(KP("max_threads", 2))


func pins() -> Array[BattlefieldObject]:
	return sys.objects_of(unit, PIN)


## The visible line between the two pins, or an empty array.
func thread_segment() -> Array[Vector3]:
	var own := pins()
	if own.size() < 2:
		return []
	return [own[0].global_position, own[1].global_position]


func crosses_thread(from: Vector3, to: Vector3) -> float:
	var segment := thread_segment()
	if segment.is_empty():
		return -1.0
	return CombatGeometry.segment_cross_distance(from, to, segment[0], segment[1])


func plan_rejection(card: CardData, _planned: Array[CardCommand]) -> String:
	match handler_of(card):
		"weaver_guard":
			if state.get_resource(THREAD) < int(P(card, "thread_cost", 1)):
				return "没有线头：先用穿心箭射穿钉线。"
		"weaver_cowoven":
			if pins().size() < 2:
				return "需要场上有两枚钉。"
		"weaver_pull", "weaver_reel":
			if pins().is_empty():
				return "场上没有自己的钉。"
	return ""


# ---------- Cards ----------

func cast_weaver_web(command: CardCommand) -> void:
	var card := command.card_data
	var point := absolute_point(command, card.range_distance)
	var own := pins()
	while own.size() >= int(KP("max_pins", 2)):
		sys.remove_object(own.pop_front())
	var pin := sys.spawn_object(PIN, unit, point, expires_next_round())
	_decorate_pin(pin)
	var area := CombatGeometry.circle(point, W(float(P(card, "radius", 70.0))))
	sys.flash_shapes([area], PIN_COLOR, 0.35)
	for enemy in sys.units_in(area, sys.enemies_of(unit)):
		strike(enemy, card.damage, command)
	_refresh_thread()


func cast_weaver_pierce(command: CardCommand) -> void:
	var card := command.card_data
	var direction := aim_dir(command)
	var start := origin()
	var cross := crosses_thread(start, start + direction * W(card.range_distance))
	var hits := [0]
	shoot(command, direction, {"pierce_after": cross}, func(target: CombatUnit3D, info: Dictionary) -> void:
		var threaded := cross >= 0.0 and float(info["distance"]) >= cross
		var amount := card.damage if hits[0] == 0 else int(P(card, "pierce_damage", 4))
		hits[0] += 1
		hit(target, amount, command, info)
		if threaded and not state.round_flags.has("threaded"):
			state.round_flags["threaded"] = true
			state.set_resource(THREAD, state.get_resource(THREAD) + 1, max_threads())
			for pin in pins():
				pin.expires_round = expires_next_round()
				_decorate_pin(pin)
			sys.message(unit, "线头 +1", &"gain")
	)


func cast_weaver_pull(command: CardCommand) -> void:
	var card := command.card_data
	var pin := _pin_near(command.target_position_3d, card.range_distance)
	if pin == null:
		fizzle(command, "范围内没有钉")
		return
	pin.global_position = CombatGeometry.clamp_point(
		pin.global_position, command.target_position_3d, W(card.move_distance)
	)
	pin.global_position.y = origin().y
	_refresh_thread()


func cast_weaver_guard(command: CardCommand) -> void:
	var card := command.card_data
	var cost := int(P(card, "thread_cost", 1))
	if state.get_resource(THREAD) < cost:
		fizzle(command, "没有线头")
		return
	var target := _ally_near(command.target_position_3d, card.range_distance)
	if target == null:
		fizzle(command, "范围内没有友军")
		return
	state.set_resource(THREAD, state.get_resource(THREAD) - cost, max_threads())
	sys.add_protection(target, card.shield, expires_next_round())


func cast_weaver_reel(command: CardCommand) -> void:
	var card := command.card_data
	var pin := _pin_near(command.target_position_3d, card.range_distance)
	if pin == null:
		fizzle(command, "范围内没有钉")
		return
	var from := pin.global_position
	var lane := CombatGeometry.rect(
		from, CombatGeometry.flat_direction(from, origin()),
		CombatGeometry.flat_distance(from, origin()), W(shot_width(card))
	)
	sys.flash_shapes([lane], PIN_COLOR, 0.3)
	var first := sys.nearest(from, sys.units_in(lane, sys.enemies_of(unit)))
	if first != null:
		strike(first, card.damage, command)
	sys.remove_object(pin)
	_refresh_thread()


func cast_weaver_cowoven(command: CardCommand) -> void:
	var card := command.card_data
	if pins().size() < 2:
		fizzle(command, "需要两枚钉")
		return
	var target := _ally_near(command.target_position_3d, card.range_distance)
	if target == null:
		fizzle(command, "范围内没有友军")
		return
	state.battle_flags["cowoven"] = {
		"unit": target, "expires": expires_next_round(), "bonus": int(P(card, "bonus_damage", 4)),
	}
	sys.message(target, "共织魔网", &"gain")


# ---------- 共织魔网 follow-up ----------

func on_damage_dealt(target: CombatUnit3D, _amount: int, command: CardCommand, tags: Dictionary) -> void:
	_check_cowoven(unit, target, command, tags)


func on_ally_damage_dealt(source: CombatUnit3D, target: CombatUnit3D, command: CardCommand, tags: Dictionary) -> void:
	_check_cowoven(source, target, command, tags)


func _check_cowoven(source: CombatUnit3D, target: CombatUnit3D, command: CardCommand, tags: Dictionary) -> void:
	var buff: Dictionary = state.battle_flags.get("cowoven", {})
	if buff.is_empty() or buff.get("unit") != source:
		return
	if not bool(tags.get("direct_shot", false)) or bool(tags.get("bonus", false)):
		return
	var shot_origin: Vector3 = tags.get("shot_origin", source.global_position)
	if crosses_thread(shot_origin, target.global_position) < 0.0:
		return
	state.battle_flags.erase("cowoven")
	# 追加射击不是第三张牌，也不再触发自身。
	sys.deal_damage(source, target, int(buff["bonus"]), command, {"bonus": true})
	sys.message(target, "共织追击", &"gain")


# ---------- Events ----------

func on_round_end() -> void:
	var buff: Dictionary = state.battle_flags.get("cowoven", {})
	if not buff.is_empty() and (sys.round_index >= int(buff["expires"]) or pins().size() < 2):
		state.battle_flags.erase("cowoven")
	_refresh_thread.call_deferred()


func on_object_expired(_object: BattlefieldObject) -> void:
	_refresh_thread.call_deferred()


func resource_text() -> String:
	return "线头 %d/%d" % [state.get_resource(THREAD), max_threads()]


func status_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for other_state: CombatUnitState in sys.states.values():
		var buff: Dictionary = other_state.battle_flags.get("cowoven", {})
		if not buff.is_empty() and buff.get("unit") == unit:
			result.append({"id": &"cowoven", "label": "共织", "text": "共织", "tooltip": "共织魔网：首发穿线直射命中追加伤害一次。"})
	return result


# ---------- Previews ----------

func preview_weaver_pierce(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	return [line_shape(card, from, direction)] if direction.length() > 0.001 else []


func preview_weaver_pull(card: CardData, _from: Vector3, aim: Dictionary) -> Array:
	return _preview_pin(card, aim)


func preview_weaver_reel(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var shapes := _preview_pin(card, aim)
	var pin := _pin_near(aim.get("point", from), card.range_distance, from)
	if pin != null:
		shapes.append(CombatGeometry.rect(
			pin.global_position, CombatGeometry.flat_direction(pin.global_position, from),
			CombatGeometry.flat_distance(pin.global_position, from), W(shot_width(card))
		))
	return shapes


func preview_weaver_guard(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	return _preview_ally(card, from, aim)


func preview_weaver_cowoven(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	return _preview_ally(card, from, aim)


func _preview_pin(card: CardData, aim: Dictionary) -> Array:
	var pin := _pin_near(aim.get("point", origin()), card.range_distance, aim.get("origin", origin()))
	return [] if pin == null else [CombatGeometry.circle(pin.global_position, 0.45)]


func _preview_ally(card: CardData, from: Vector3, aim: Dictionary) -> Array:
	var target := _ally_near(aim.get("point", from), card.range_distance, from)
	return [] if target == null else [CombatGeometry.circle(target.global_position, 0.8)]


# ---------- Helpers ----------

## Own pin closest to the aimed point, within reach of the caster.
func _pin_near(point: Vector3, reach: float, from: Variant = null) -> BattlefieldObject:
	var start: Vector3 = origin() if from == null else from
	var best: BattlefieldObject = null
	var best_distance := INF
	for pin in pins():
		if CombatGeometry.flat_distance(start, pin.global_position) > W(reach) + 0.01:
			continue
		var distance := CombatGeometry.flat_distance(point, pin.global_position)
		if distance < best_distance:
			best = pin
			best_distance = distance
	return best


func _ally_near(point: Vector3, reach: float, from: Variant = null) -> CombatUnit3D:
	var start: Vector3 = origin() if from == null else from
	var candidates: Array[CombatUnit3D] = []
	for ally in sys.allies_of(unit):
		var ally_position := start if ally == unit else ally.global_position
		if CombatGeometry.flat_distance(start, ally_position) <= W(reach) + 0.01:
			candidates.append(ally)
	return sys.nearest(point, candidates)


func _decorate_pin(pin: BattlefieldObject) -> void:
	var left := pin.expires_round - sys.round_index + 1
	pin.set_visuals(
		[object_visual(CombatGeometry.circle(Vector3.ZERO, 0.28), PIN_COLOR, 0.55)],
		"钉·%d轮" % left, PIN_COLOR
	)


func _refresh_thread() -> void:
	if _thread_visual != null and is_instance_valid(_thread_visual):
		_thread_visual.queue_free()
	_thread_visual = null
	for pin in pins():
		_decorate_pin(pin)
	var segment := thread_segment()
	if segment.is_empty():
		return
	_thread_visual = ShapeVisual3D.dashed_line(
		segment[0] + Vector3.UP * 0.1, segment[1] + Vector3.UP * 0.1, PIN_COLOR
	)
	sys.add_child(_thread_visual)

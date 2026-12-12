extends UnitBrain
## Simple hero pilot for automated duels (test tooling, not shipped AI).
## It plays every class by its basic loop so smoke tests exercise real cards.


func decide() -> void:
	var target := nearest_foe()
	if target == null:
		return
	var id := String(state.definition.unit_id)
	call("_open_" + id, target)
	_fill(target)


## Best damaging normal card in reach, else walk into basic attack range;
## then any damaging instant that still fits.
func _fill(target: CombatUnit3D) -> void:
	if not has_primary():
		var best: CardData = null
		for candidate in state.definition.cards:
			if candidate.action_timing != CardData.ActionTiming.PRIMARY or candidate.damage <= 0:
				continue
			if candidate.targeting_type != CardData.TargetingType.DIRECTION or candidate.ability_params.has("aim"):
				continue
			if not can_use(candidate) or gap(target) > W(candidate.range_distance) * 0.95:
				continue
			if candidate.card_id == "stalker_ambush" and sys.objects_of(unit, &"retreat_mark").is_empty() and not _planned("stalker_step"):
				continue
			if best == null or candidate.damage > best.damage:
				best = candidate
		if best != null:
			use_dir(best, target.global_position)
		else:
			attack_or_approach(target)
	for candidate in state.definition.cards:
		if commands.size() >= ActionBeatPlan.MAX_PLANNED_COMMANDS:
			break
		if candidate.action_timing != CardData.ActionTiming.INSTANT or candidate.damage <= 0:
			continue
		if candidate.targeting_type != CardData.TargetingType.DIRECTION:
			continue
		if can_use(candidate) and gap(target) <= W(candidate.range_distance) * 0.95:
			use_dir(candidate, target.global_position)


func _planned(card_id: String) -> bool:
	for command in commands:
		if command.card_data.card_id == card_id:
			return true
	return false


func _side(target: CombatUnit3D, distance: float) -> Vector3:
	var sign_value := 1.0 if sys.round_index % 2 == 0 else -1.0
	return cursor + CombatGeometry.rotate_flat(toward(target.global_position), 90.0 * sign_value) * distance


func _open_weaver(target: CombatUnit3D) -> void:
	# 把钉横在自己与目标之间，随后穿线。
	var web := card("weaver_web")
	if can_use(web) and gap(target) <= W(1100.0):
		var middle := cursor.lerp(target.global_position, 0.45)
		var lateral := CombatGeometry.rotate_flat(toward(target.global_position), 90.0) * W(150.0)
		use_point(web, middle + (lateral if sys.round_index % 2 == 0 else -lateral))


func _open_tide(target: CombatUnit3D) -> void:
	var walk := card("tide_walk")
	if can_use(walk) and gap(target) <= W(900.0):
		use_point(walk, _side(target, W(150.0)))


func _open_pact(target: CombatUnit3D) -> void:
	var volley := card("pact_volley")
	if state.get_resource(&"charge") >= 3 and can_use(volley) and gap(target) <= W(950.0):
		use_none(card("pact_farcast"))
		use_dir(volley, target.global_position)


func _open_stalker(target: CombatUnit3D) -> void:
	var step := card("stalker_step")
	if can_use(step) and gap(target) <= W(600.0):
		use_point(step, _side(target, W(250.0)))


func _open_knell(target: CombatUnit3D) -> void:
	var has_band := not sys.objects_of(unit, &"ward_band").is_empty()
	if not has_band:
		var rune := card("knell_rune")
		if can_use(rune) and gap(target) <= W(800.0):
			var axis := CombatGeometry.rotate_flat(toward(target.global_position), 90.0)
			var aims: Array[Dictionary] = [
				{"type": "position", "point": target.global_position, "raw": target.global_position},
				{"type": "direction", "direction": axis},
			]
			use_aims(rune, aims)
			use_none(card("knell_toll"))
	elif can_use(card("knell_shatter")):
		use_none(card("knell_shatter"))

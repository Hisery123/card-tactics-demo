extends UnitBrain
## 强盗弓箭手：远处蓄暗箭并封路，被贴近时逃脱，其余时间用毒箭消耗。


func decide() -> void:
	var target := focus(&"bandit_focus")
	if target == null:
		return
	var dark := card("archer_dark")
	var trap := card("archer_trap")
	var escape := card("archer_escape")
	var threat := nearest_foe()
	var threat_distance := gap(threat)
	if bool(kit.call("is_charged")):
		var mark := _best_in_sector(dark)
		if mark != null and can_use(dark):
			use_dir(dark, mark.global_position)
			_place_trap(trap, threat)
			return
		# 扇区内无人：弃射，本轮改做别的（不移动也会在轮末弃射）。
	if threat_distance < W(250.0) and can_use(escape):
		use_point(escape, point_away(threat.global_position, W(escape.move_distance)))
	elif kit.call("sector") == null and can_use(dark) and gap(target) <= W(dark.range_distance) * 0.9:
		# 首轮蓄势：扇区对准集火目标（队友的绳圈目标优先）。
		var aimed := sys.ai_notes.get(&"rope_target", target) as CombatUnit3D
		if not is_instance_valid(aimed) or not aimed.is_alive():
			aimed = target
		use_dir(dark, aimed.global_position)
		_place_trap(trap, threat)
		return
	else:
		_place_trap(trap, threat)
	if gap(target) <= attack_range() * 0.97:
		use_attack(target)
	else:
		use_basic_move(point_near(target, attack_range() * 0.85))


## Trap on the likely approach path of the nearest hero.
func _place_trap(trap: CardData, threat: CombatUnit3D) -> void:
	if threat == null or not can_use(trap):
		return
	var distance := gap(threat)
	if distance > W(700.0) or distance < W(120.0):
		return
	use_point(trap, cursor + toward(threat.global_position) * minf(W(trap.range_distance), distance * 0.55))


func _best_in_sector(dark: CardData) -> CombatUnit3D:
	var sector := kit.call("sector") as BattlefieldObject
	if sector == null:
		return null
	var shape := CombatGeometry.cone(
		sector.global_position, sector.data["dir"], W(dark.range_distance), float(dark.ability_params.get("sector_angle", 90.0))
	)
	var best: CombatUnit3D = null
	var best_score := INF
	for foe in sys.units_in(shape, foes(), 0.0):
		# 被绳圈或缠绕限制的目标更容易命中。
		var score := gap(foe)
		if foe.beat_movement_locked or not sys.objects_of_kind(&"rope_ring").filter(func(ring: BattlefieldObject) -> bool: return ring.data.get("target") == foe).is_empty():
			score -= 100.0
		if score < best_score:
			best = foe
			best_score = score
	return best

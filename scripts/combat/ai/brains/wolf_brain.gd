extends UnitBrain
## 野狼：咬完就跑，够得着就扑，够不着先疾奔再扑；成群时从两侧包夹。


func decide() -> void:
	var target := focus(&"pack_focus")
	if target == null:
		return
	var pounce := card("wolf_pounce")
	var sprint := card("wolf_sprint")
	var distance := gap(target)
	if distance <= attack_range() * 0.95:
		use_attack(target)
		# 攻击后疾奔脱离，不站在原地挨打。
		use_point(sprint, point_away(target.global_position, W(sprint.move_distance)))
		return
	if can_use(pounce) and distance <= W(pounce.range_distance) * 0.95:
		use_dir(pounce, target.global_position)
		return
	if can_use(pounce) and can_use(sprint) and distance <= W(pounce.range_distance + sprint.move_distance) * 0.9:
		use_point(sprint, _flank_point(target))
		use_dir(pounce, target.global_position)
		return
	if distance > W(state.definition.move_distance) + attack_range():
		use_point(sprint, _flank_point(target))
	use_basic_move(point_near(target, attack_range() * 0.8))


## Pack members approach from alternating sides.
func _flank_point(target: CombatUnit3D) -> Vector3:
	var index := sys.allies_of(unit).find(unit)
	var side := 35.0 if index % 2 == 0 else -35.0
	var approach := CombatGeometry.rotate_flat(toward(target.global_position), side)
	return cursor + approach * maxf(gap(target) - attack_range(), 0.5)

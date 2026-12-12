extends UnitBrain
## 狼王：先召唤狼群并指定集火目标，再用狩猎疾奔切入撕裂。


func decide() -> void:
	var target := focus(&"pack_focus")
	if target == null:
		return
	var summon := card("king_summon")
	var rend := card("king_rend")
	var hunt := card("king_hunt")
	var distance := gap(target)
	if can_use(summon):
		# 召唤时保持距离，让狼群先上。
		if distance < W(350.0):
			use_point(hunt, point_away(target.global_position, W(hunt.move_distance)))
		use_none(summon)
		return
	if can_use(rend):
		if distance <= W(rend.range_distance) * 0.9:
			use_dir(rend, target.global_position)
			return
		if can_use(hunt) and distance <= W(rend.range_distance + hunt.move_distance) * 0.92:
			use_point(hunt, point_near(target, W(rend.range_distance) * 0.7))
			use_dir(rend, target.global_position)
			return
	if distance <= attack_range() * 0.95:
		use_attack(target)
		return
	if distance > W(state.definition.move_distance) + attack_range():
		use_point(hunt, point_near(target, attack_range()))
	use_basic_move(point_near(target, attack_range() * 0.8))

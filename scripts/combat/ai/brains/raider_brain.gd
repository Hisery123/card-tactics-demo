extends UnitBrain
## 强盗劫掠者：按三式当前段选择站位；弓箭手蓄势时用绳索留人。


func decide() -> void:
	var target := _pick_target()
	if target == null:
		return
	announce(&"bandit_focus", target)
	var forms := card("raider_forms")
	var rope := card("raider_rope")
	var charge := card("raider_charge")
	var raider := kit as Object
	var form: Dictionary = raider.call("current_form", forms)
	var distance := gap(target)
	var ringed: Array = raider.call("ringed_units")
	var archer_charging := false
	for ally in allies_with_kit("archer_kit.gd"):
		if sys.get_kit(ally).call("sector") != null:
			archer_charging = true
	if can_use(rope) and not ringed.has(target) and distance <= W(rope.range_distance) * 0.95:
		if archer_charging or distance > W(300.0):
			announce(&"rope_target", target)
			use_dir(rope, target.global_position)
			return
	var reach := W(float(form.get("range", 240.0)))
	match str(form.get("kind", "")):
		"sweep", "chop":
			# 让目标落在最佳区：横扫取外缘，竖劈取中线。
			var ideal := reach - W(30.0)
			if distance <= reach:
				use_dir(forms, target.global_position)
				return
			if can_use(charge) and distance <= reach + W(charge.move_distance) * 0.95:
				use_point(charge, point_near(target, ideal))
				use_dir(forms, target.global_position)
				return
		"axe":
			var sweet := W(float(form.get("sweet_min_flight", 400.0)))
			if distance <= reach * 0.95:
				if distance < sweet and can_use(charge):
					use_point(charge, point_away(target.global_position, W(charge.move_distance)))
				use_dir(forms, target.global_position)
				return
	if distance <= attack_range() * 0.95:
		use_attack(target)
		return
	if distance > W(state.definition.move_distance) + reach:
		use_point(charge, point_near(target, reach * 0.8))
	use_basic_move(point_near(target, reach * 0.8))


func _pick_target() -> CombatUnit3D:
	for ringed: CombatUnit3D in kit.call("ringed_units"):
		if is_instance_valid(ringed) and ringed.is_alive():
			return ringed
	return focus(&"bandit_focus")

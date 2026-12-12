extends UnitBrain
## 树妖：树苗守一侧、长矛打另一侧；被贴近或有追击者配合时用根须定身。


func decide() -> void:
	var target := focus(&"pack_focus")
	if target == null:
		return
	var spear := card("treant_spear")
	var sapling := card("treant_sapling")
	var root := card("treant_root")
	var distance := gap(target)
	if can_use(sapling) and distance <= W(sapling.range_distance + 150.0):
		# 树苗种在目标侧翼，逼它朝另一侧闪避。
		var side := 1.0 if sys.round_index % 2 == 0 else -1.0
		var lateral := CombatGeometry.rotate_flat(toward(target.global_position), 90.0 * side)
		use_point(sapling, target.global_position + lateral * W(150.0))
	var has_chasers := not allies_with_kit("wolf_kit.gd").is_empty()
	if can_use(root) and distance <= W(root.range_distance) * 0.95 and (has_chasers or distance < W(350.0)):
		use_dir(root, target.global_position)
		return
	if distance < W(200.0):
		# 贴身时长矛无力：后撤拉开距离。
		use_basic_move(point_away(target.global_position, W(state.definition.move_distance)))
		return
	if distance <= W(spear.range_distance) * 0.97:
		use_dir(spear, target.global_position)
	else:
		use_basic_move(point_near(target, W(spear.range_distance) * 0.8))

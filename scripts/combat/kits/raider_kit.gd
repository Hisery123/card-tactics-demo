extends UnitKit
## 强盗劫掠者：三式轮换，绳圈困人。

const RING := &"rope_ring"
const RING_COLOR := Color(0.95, 0.6, 0.25)


func setup() -> void:
	wants_tick = true


func stage() -> int:
	return int(state.battle_flags.get("stage", 0))


func forms(card: CardData) -> Array:
	return P(card, "forms", []) as Array


func current_form(card: CardData) -> Dictionary:
	var all := forms(card)
	return {} if all.is_empty() else all[stage() % all.size()]


func card_note(card: CardData) -> String:
	if handler_of(card) == "raider_forms":
		return str(current_form(card).get("name", ""))
	return ""


func is_offensive(command: CardCommand) -> bool:
	return handler_of(command.card_data) != "move"


func animation_for(command: CardCommand) -> String:
	if handler_of(command.card_data) == "raider_forms":
		return str(current_form(command.card_data).get("animation", "Attack"))
	return super.animation_for(command)


# ---------- 劫掠三式 ----------

func cast_raider_forms(command: CardCommand) -> void:
	var card := command.card_data
	var form := current_form(card)
	# 执行即进入下一式；被跳过的指令不会走到这里。
	state.battle_flags["stage"] = (stage() + 1) % maxi(forms(card).size(), 1)
	sys.state_changed.emit()
	var direction := aim_dir(command)
	match str(form.get("kind", "")):
		"sweep", "chop":
			await sys.windup(form_shapes(form, origin(), direction), float(form.get("windup", 0.3)))
			var shapes := form_shapes(form, origin(), direction)
			var targets := sys.units_in(shapes[0], sys.enemies_of(unit))
			for target in targets:
				strike(target, int(form["damage"]), command)
				# 最佳区按单位中心判定。
				if CombatGeometry.contains(shapes[1], target.global_position):
					_cruelty(target)
			if targets.is_empty():
				sys.message(unit, "%s 落空" % str(form["name"]), &"miss")
		"axe":
			shoot(command, direction, {
				"range": float(form["range"]), "width": float(form["width"]), "speed": float(form["speed"]),
			}, func(target: CombatUnit3D, info: Dictionary) -> void:
				hit(target, int(form["damage"]), command, info)
				if float(info["distance"]) >= W(float(form.get("sweet_min_flight", 400.0))):
					_cruelty(target)
			)


## [hit area, sweet zone] for melee forms, [lane] for the axe.
func form_shapes(form: Dictionary, from: Vector3, direction: Vector3) -> Array:
	match str(form.get("kind", "")):
		"sweep":
			var reach := W(float(form["range"]))
			return [
				CombatGeometry.cone(from, direction, reach, float(form["angle"])),
				CombatGeometry.cone(from, direction, reach, float(form["angle"]), reach - W(float(form["sweet_depth"]))),
			]
		"chop":
			return [
				CombatGeometry.rect(from, direction, W(float(form["range"])), W(float(form["width"]))),
				CombatGeometry.rect(from, direction, W(float(form["range"])), W(float(form["sweet_width"]))),
			]
		"axe":
			return [CombatGeometry.rect(from, direction, W(float(form["range"])), W(float(form["width"])))]
	return []


func _cruelty(target: CombatUnit3D) -> void:
	sys.apply_dot(target, &"bleed", "流血", int(KP("bleed_damage", 1)), int(KP("bleed_ticks", 2)), unit)


# ---------- 捕猎绳索 ----------

func cast_raider_rope(command: CardCommand) -> void:
	var card := command.card_data
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage, command, info)
		var ring := sys.spawn_object(RING, unit, target.global_position, expires_next_round(), {
			"target": target, "radius": W(float(P(card, "ring_radius", 150.0))), "slow": float(P(card, "slow", 20.0)),
		})
		ring.set_visuals(
			[object_visual(CombatGeometry.circle(Vector3.ZERO, float(ring.data["radius"])), RING_COLOR, 0.12)],
			"绳圈·次轮末拉回", RING_COLOR
		)
		sys.apply_slow(target, float(ring.data["slow"]))
	)


func on_round_start() -> void:
	for ring in sys.objects_of(unit, RING):
		var target := ring.data["target"] as CombatUnit3D
		if is_instance_valid(target) and target.is_alive():
			sys.apply_slow(target, float(ring.data["slow"]))
			ring.set_label("绳圈·本轮末拉回")


func on_physics_tick() -> void:
	for ring in sys.objects_of(unit, RING):
		var target := ring.data["target"] as CombatUnit3D
		if not is_instance_valid(target) or not target.is_alive():
			sys.remove_object(ring)
		elif CombatGeometry.flat_distance(ring.global_position, target.global_position) > float(ring.data["radius"]):
			# 首次出圈即解脱。
			sys.message(target, "挣脱绳圈", &"gain")
			sys.remove_object(ring)


func on_object_expired(object: BattlefieldObject) -> void:
	if object.kind != RING:
		return
	# 次轮结束仍在圈内才拉回；拉回不追溯已结束的攻击。
	var target := object.data["target"] as CombatUnit3D
	if is_instance_valid(target) and target.is_alive():
		target.teleport_to_world_position(object.global_position)
		sys.message(target, "被绳索拉回", &"status")


func ringed_units() -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	for ring in sys.objects_of(unit, RING):
		result.append(ring.data["target"] as CombatUnit3D)
	return result


func status_entries() -> Array[Dictionary]:
	var card := state.find_card("raider_forms")
	if card == null:
		return []
	var form := current_form(card)
	return [{
		"id": StringName("form_%d" % stage()), "label": str(form.get("name", "")),
		"text": "下一式·%s" % str(form.get("name", "")),
		"tooltip": "劫掠三式当前段：%s。%s" % [str(form.get("name", "")), str(form.get("hint", ""))],
	}]

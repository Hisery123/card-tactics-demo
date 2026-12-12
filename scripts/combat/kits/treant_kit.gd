extends UnitKit
## 树妖：远投长矛，树苗守侧翼，根须定身。

const SAPLING := &"sapling"
const SAPLING_COLOR := Color(0.45, 0.85, 0.35)


func setup() -> void:
	wants_tick = true


## 自然亲和：范围内至少一枚未激活的自有树苗，拍末回复，不按数量叠加。
func on_beat_end_after_damage() -> void:
	var radius := W(float(KP("affinity_radius", 350.0)))
	for sapling in sys.objects_of(unit, SAPLING):
		if bool(sapling.data.get("triggered", false)):
			continue
		if CombatGeometry.flat_distance(origin(), sapling.global_position) <= radius:
			sys.heal(unit, int(KP("affinity_heal", 1)))
			return


func spear_damage(card: CardData, flight_world: float) -> int:
	var flight := flight_world / CardSpatial3D.CARD_UNITS_TO_WORLD
	var ratio := clampf((flight - float(P(card, "near_distance", 200.0))) / float(P(card, "scale_span", 600.0)), 0.0, 1.0)
	return roundi(float(card.damage) + float(P(card, "far_bonus", 9.0)) * ratio)


func cast_treant_spear(command: CardCommand) -> void:
	var card := command.card_data
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		# 取实际飞行距离（发射点到命中单位）。
		var flight := CombatGeometry.flat_distance(info["origin"], target.global_position)
		hit(target, spear_damage(card, flight), command, info)
	)


func cast_treant_sapling(command: CardCommand) -> void:
	var card := command.card_data
	var point := absolute_point(command, card.range_distance)
	var placed := sys.spawn_object(SAPLING, unit, point, sys.round_index + int(P(card, "lifetime_rounds", 3)), {
		"alert_radius": W(float(P(card, "alert_radius", 160.0))),
		"chase_distance": W(float(P(card, "chase_distance", 220.0))),
		"chase_beats": float(P(card, "chase_beats", 1.0)),
		"blast_radius": W(float(P(card, "blast_radius", 90.0))),
		"damage": card.damage, "command": command, "triggered": false,
	}, sys.round_index + 1)
	placed.set_visuals([
		object_visual(CombatGeometry.circle(Vector3.ZERO, float(placed.data["alert_radius"])), SAPLING_COLOR, 0.06),
		object_visual(CombatGeometry.circle(Vector3.ZERO, 0.3), SAPLING_COLOR, 0.6),
	], "树苗·未警戒", SAPLING_COLOR)


func on_round_start() -> void:
	for sapling in sys.objects_of(unit, SAPLING):
		if sapling.is_active(sys.round_index) and not bool(sapling.data["triggered"]):
			sapling.set_label("树苗·警戒")


func on_physics_tick() -> void:
	for sapling in sys.objects_of(unit, SAPLING):
		if bool(sapling.data["triggered"]) or not sapling.is_active(sys.round_index):
			continue
		var prey := sys.nearest(sapling.global_position, sys.enemies_of(unit))
		if prey != null and CombatGeometry.flat_distance(sapling.global_position, prey.global_position) <= float(sapling.data["alert_radius"]):
			sapling.data["triggered"] = true
			sapling.set_label("树苗·追击")
			sys.track(_chase.bind(sapling, prey))


func _chase(sapling: BattlefieldObject, prey: CombatUnit3D) -> void:
	var budget: float = sapling.data["chase_distance"]
	var seconds: float = float(sapling.data["chase_beats"]) * sys.beat_seconds
	var speed := budget / maxf(seconds, 0.05)
	var travelled := 0.0
	var elapsed := 0.0
	while is_instance_valid(sapling) and is_instance_valid(prey) and prey.is_alive():
		var gap := CombatGeometry.flat_distance(sapling.global_position, prey.global_position)
		if gap <= 0.35 or travelled >= budget or elapsed >= seconds:
			break
		var step := minf(speed * sapling.get_physics_process_delta_time(), minf(gap, budget - travelled))
		sapling.global_position += CombatGeometry.flat_direction(sapling.global_position, prey.global_position) * step
		travelled += step
		elapsed += sapling.get_physics_process_delta_time()
		await sys.get_tree().physics_frame
	if not is_instance_valid(sapling):
		return
	var blast := CombatGeometry.circle(sapling.global_position, float(sapling.data["blast_radius"]))
	sys.flash_shapes([blast], SAPLING_COLOR, 0.35)
	for enemy in sys.units_in(blast, sys.enemies_of(unit)):
		strike(enemy, int(sapling.data["damage"]), sapling.data["command"])
	sys.remove_object(sapling)


func cast_treant_root(command: CardCommand) -> void:
	var card := command.card_data
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage, command, info)
		# 停止本拍剩余移动，不取消攻击，不跨轮。
		target.lock_beat_movement()
		sys.message(target, "缠绕", &"status")
	)


func status_entries() -> Array[Dictionary]:
	return []

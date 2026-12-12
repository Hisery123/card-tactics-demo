extends UnitKit
## 强盗弓箭手：淬毒普攻，两轮暗箭，捕兽夹封路。

const SECTOR := &"dark_sector"
const TRAP := &"trap"
const SECTOR_COLOR := Color(0.75, 0.3, 0.95)
const TRAP_COLOR := Color(0.9, 0.35, 0.3)


func setup() -> void:
	wants_tick = true


func on_basic_attack_hit(target: CombatUnit3D, _command: CardCommand) -> void:
	sys.apply_dot(target, &"poison", "中毒", int(KP("poison_damage", 1)), int(KP("poison_ticks", 2)), unit)


# ---------- 暗箭 ----------

func sector() -> BattlefieldObject:
	var own := sys.objects_of(unit, SECTOR)
	return null if own.is_empty() else own[0]


## True from the round after charging, while the archer has not moved.
func is_charged() -> bool:
	var charge := sector()
	return charge != null and charge.created_round < sys.round_index


func is_offensive(command: CardCommand) -> bool:
	if handler_of(command.card_data) == "archer_dark":
		return is_charged()
	return super.is_offensive(command)


func animation_for(command: CardCommand) -> String:
	if handler_of(command.card_data) == "archer_dark" and not is_charged():
		return str(P(command.card_data, "charge_animation", "Charge"))
	return super.animation_for(command)


func card_note(card: CardData) -> String:
	if handler_of(card) == "archer_dark":
		return "放箭" if is_charged() else "蓄势"
	return ""


func cast_archer_dark(command: CardCommand) -> void:
	var card := command.card_data
	var charge := sector()
	if charge == null:
		# 首轮：公开 90° 扇区，无伤害，不进入休整。
		state.cooldown_until.erase(card.card_id)
		var placed := sys.spawn_object(SECTOR, unit, origin(), expires_next_round(), {"dir": aim_dir(command)})
		placed.set_visuals([object_visual(
			CombatGeometry.cone(Vector3.ZERO, aim_dir(command), W(card.range_distance), float(P(card, "sector_angle", 90.0))),
			SECTOR_COLOR, 0.08
		)], "暗箭蓄势", SECTOR_COLOR)
		return
	var moved := CombatGeometry.flat_distance(origin(), charge.global_position) > 0.15
	var sector_dir: Vector3 = charge.data["dir"]
	sys.remove_object(charge)
	if moved or charge.created_round >= sys.round_index:
		fizzle(command, "蓄势中断")
		return
	# 放箭方向必须落在公开扇区内。
	var half := float(P(card, "sector_angle", 90.0)) * 0.5
	var direction := aim_dir(command)
	var angle := rad_to_deg(sector_dir.signed_angle_to(direction, Vector3.UP))
	direction = CombatGeometry.rotate_flat(sector_dir, clampf(angle, -half, half))
	shoot(command, direction, {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage, command, info)
	)


func on_round_end() -> void:
	var charge := sector()
	if charge == null:
		return
	var moved := CombatGeometry.flat_distance(origin(), charge.global_position) > 0.15
	# 移动或次轮未放箭都算弃射，弃射后开始休整。
	if moved or charge.created_round < sys.round_index:
		sys.remove_object(charge)
		var card := state.find_card("archer_dark")
		if card != null:
			state.cooldown_until[card.card_id] = sys.round_index + card.cooldown_rounds
		sys.message(unit, "暗箭弃射", &"miss")


func on_object_expired(_object: BattlefieldObject) -> void:
	pass


# ---------- 捕兽夹 ----------

func cast_archer_trap(command: CardCommand) -> void:
	var card := command.card_data
	var point := absolute_point(command, card.range_distance)
	var placed := sys.spawn_object(TRAP, unit, point, sys.round_index + int(P(card, "lifetime_rounds", 3)), {
		"radius": W(float(P(card, "trigger_radius", 60.0))), "damage": card.damage,
		"slow": float(P(card, "slow", 30.0)), "command": command,
	}, sys.round_index + 1)
	placed.set_visuals(
		[object_visual(CombatGeometry.circle(Vector3.ZERO, float(placed.data["radius"])), TRAP_COLOR, 0.18)],
		"捕兽夹·未激活", TRAP_COLOR
	)


func on_round_start() -> void:
	for trap in sys.objects_of(unit, TRAP):
		if trap.is_active(sys.round_index):
			trap.set_label("捕兽夹")


func on_physics_tick() -> void:
	for trap in sys.objects_of(unit, TRAP):
		if not trap.is_active(sys.round_index):
			continue
		for enemy in sys.enemies_of(unit):
			if CombatGeometry.flat_distance(trap.global_position, enemy.global_position) <= float(trap.data["radius"]):
				strike(enemy, int(trap.data["damage"]), trap.data["command"])
				sys.apply_slow(enemy, float(trap.data["slow"]))
				sys.message(enemy, "踩中捕兽夹", &"status")
				sys.remove_object(trap)
				break


func status_entries() -> Array[Dictionary]:
	if sector() != null:
		return [{"id": &"dark_charge", "label": "暗箭蓄势", "text": "暗箭蓄势", "tooltip": "暗箭：下一轮将向公开扇区内放箭；移动会打断蓄势。"}]
	return []

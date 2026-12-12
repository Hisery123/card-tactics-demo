class_name UnitKit
extends RefCounted
## Base of every class / enemy rule set.
##
## A kit maps its cards to `cast_<handler>` coroutines (handler defaults to
## the card id) and reacts to round / beat events. All numbers come from the
## card (`CardData` fields and `ability_params`) or `definition.kit_params`,
## so balance changes never touch scripts.

var sys: AbilitySystem
var unit: CombatUnit3D
var state: CombatUnitState
## Kits with battlefield objects that react mid-beat ask for physics ticks.
var wants_tick: bool = false


func setup() -> void:
	pass


## Called when the battle is torn down.
func release() -> void:
	sys = null
	unit = null
	state = null


# ---------- Data access ----------

func P(card: CardData, key: String, fallback: Variant = 0.0) -> Variant:
	return card.ability_params.get(key, fallback)


func KP(key: String, fallback: Variant = 0.0) -> Variant:
	if state.definition == null:
		return fallback
	return state.definition.kit_params.get(key, fallback)


func W(card_units: float) -> float:
	return CardSpatial3D.card_distance_to_world(card_units)


func handler_of(card: CardData) -> String:
	return str(card.ability_params.get("handler", card.card_id))


# ---------- Planning ----------

func plan_rejection(_card: CardData, _planned: Array[CardCommand]) -> String:
	return ""


func card_note(_card: CardData) -> String:
	return ""


## Where the caster will stand after this card, for chained previews. null =
## the card does not move its caster.
func predict_end(card: CardData, origin: Vector3, aim: Dictionary) -> Variant:
	var method := "predict_" + handler_of(card)
	if has_method(method):
		return call(method, card, origin, aim)
	if bool(P(card, "moves_caster", false)) and aim.has("point"):
		return aim["point"]
	return null


## Shapes shown while aiming. Built by the same helpers resolution uses.
## aim: {point, direction, raw, point2, direction2, stage}
func preview_shapes(card: CardData, origin: Vector3, aim: Dictionary) -> Array[Dictionary]:
	var method := "preview_" + handler_of(card)
	if has_method(method):
		var custom: Array[Dictionary] = []
		custom.assign(call(method, card, origin, aim))
		return custom
	var shapes: Array[Dictionary] = []
	var direction: Vector3 = aim.get("direction", Vector3.ZERO)
	match str(P(card, "shape", "")):
		"line":
			if direction.length() > 0.001:
				shapes.append(line_shape(card, origin, direction))
		"cone":
			if direction.length() > 0.001:
				shapes.append(cone_shape(card, origin, direction))
		"point_circle":
			if aim.has("point"):
				shapes.append(CombatGeometry.circle(aim["point"], W(float(P(card, "radius", 70.0)))))
	return shapes


func line_shape(card: CardData, origin: Vector3, direction: Vector3, range_override: float = -1.0, width_override: float = -1.0) -> Dictionary:
	var length := range_override if range_override > 0.0 else card.range_distance
	var width := width_override if width_override > 0.0 else shot_width(card)
	return CombatGeometry.rect(origin, direction, W(length), W(width))


func cone_shape(card: CardData, origin: Vector3, direction: Vector3) -> Dictionary:
	return CombatGeometry.cone(origin, direction, W(card.range_distance), float(P(card, "angle", 90.0)))


func shot_width(card: CardData) -> float:
	return card.projectile_width if card.projectile_width > 0.0 else sys.default_shot_width


# ---------- Execution ----------

func execute(command: CardCommand) -> void:
	var method := "cast_" + handler_of(command.card_data)
	if not has_method(method):
		push_warning("%s has no handler %s" % [get_script().resource_path, method])
		command.cancel()
		return
	await call(method, command)


func origin() -> Vector3:
	return unit.global_position


func aim_dir(command: CardCommand) -> Vector3:
	var direction := command.get_aim_direction_3d() if command.has_aim_intent_3d else command.get_flat_direction_3d()
	if direction.length() <= 0.001:
		direction = command.get_flat_direction_3d()
	return direction


## Planned offset re-applied from where the caster really stands now.
func relative_point(command: CardCommand, max_distance: float, min_distance: float = 0.0) -> Vector3:
	var distance := clampf(command.aim_requested_distance, W(min_distance), W(max_distance))
	var point := origin() + aim_dir(command) * distance
	point.y = origin().y
	return point


## Planned world point, pulled back into range of the caster's real position.
func absolute_point(command: CardCommand, max_distance: float) -> Vector3:
	return CombatGeometry.clamp_point(origin(), command.target_position_3d, W(max_distance))


func fizzle(command: CardCommand, reason: String) -> void:
	sys.message(unit, "%s：%s" % [command.card_data.display_name, reason], &"miss")
	command.cancel()


## Generic repositioning card: params move (distance) and speed.
func cast_move(command: CardCommand) -> void:
	var card := command.card_data
	var destination := relative_point(command, card.move_distance, float(P(card, "min_move", 0.0)))
	await sys.move_unit(unit, destination, float(P(card, "speed", 0.0)))


## Generic single straight shot dealing card.damage to the first enemy.
func cast_shot(command: CardCommand) -> void:
	var card := command.card_data
	shoot(command, aim_dir(command), {}, func(target: CombatUnit3D, info: Dictionary) -> void:
		hit(target, card.damage, command, info)
	)


func shoot(command: CardCommand, direction: Vector3, spec: Dictionary, on_hit: Callable, from: Variant = null) -> Projectile3D:
	var start: Vector3 = origin() if from == null else from
	return sys.launch_shot(command, start, direction, spec, on_hit)


## Direct-shot damage with the tags mitigation needs.
func hit(target: CombatUnit3D, amount: int, command: CardCommand, info: Dictionary = {}, extra_tags: Dictionary = {}) -> void:
	var tags := {
		"direct_shot": info.has("direction"),
		"direction": info.get("direction", Vector3.ZERO),
		"shot_origin": info.get("origin", origin()),
	}
	tags.merge(extra_tags, true)
	sys.deal_damage(unit, target, amount, command, tags)


## Melee / area damage (no projectile).
func strike(target: CombatUnit3D, amount: int, command: CardCommand, extra_tags: Dictionary = {}) -> void:
	sys.resolver.presentation_requested.emit(&"impact", command, target, target.global_position)
	sys.deal_damage(unit, target, amount, command, extra_tags)


# ---------- Events ----------

func on_round_start() -> void:
	pass


func on_beat_end_before_damage() -> void:
	pass


func on_beat_end_after_damage() -> void:
	pass


func on_round_end() -> void:
	pass


func on_basic_attack_hit(_target: CombatUnit3D, _command: CardCommand) -> void:
	pass


func on_damage_dealt(_target: CombatUnit3D, _amount: int, _command: CardCommand, _tags: Dictionary) -> void:
	pass


func modify_incoming(amount: int, _source: Node, _tags: Dictionary) -> int:
	return amount


func blocks_skip(_source: Node) -> bool:
	return false


func is_offensive(command: CardCommand) -> bool:
	return AbilitySystem.is_offensive(command.card_data)


func on_ally_damage_dealt(_source: CombatUnit3D, _target: CombatUnit3D, _command: CardCommand, _tags: Dictionary) -> void:
	pass


func on_physics_tick() -> void:
	pass


## Local-space visuals for an object this kit owns.
func object_visual(shape: Dictionary, color: Color, fill_alpha: float = 0.2) -> Node3D:
	return ShapeVisual3D.build(shape, color, fill_alpha, true)


func expires_next_round() -> int:
	return sys.round_index + 1


func on_offensive_action_started(_actor: CombatUnit3D, _command: CardCommand, _origin: Vector3) -> void:
	pass


func on_object_expired(_object: BattlefieldObject) -> void:
	pass


func on_unit_died(_dead: CombatUnit3D) -> void:
	pass


## Presentation only: name of the character action played when the card starts.
func animation_for(command: CardCommand) -> String:
	return str(command.card_data.ability_params.get("animation", ""))


# ---------- HUD ----------

func status_entries() -> Array[Dictionary]:
	return []


func resource_text() -> String:
	return ""

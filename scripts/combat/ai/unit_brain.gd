class_name UnitBrain
extends RefCounted
## Base decision maker for one enemy type. Subclasses override decide() and
## queue cards with the use_* helpers; `cursor` tracks where the unit will
## stand after the cards queued so far.

var ai: UnitAIController
var unit: CombatUnit3D
var sys: AbilitySystem
var state: CombatUnitState
var kit: UnitKit

var commands: Array[CardCommand] = []
var cursor: Vector3 = Vector3.ZERO


func plan() -> Array[CardCommand]:
	commands = []
	cursor = unit.global_position
	decide()
	return commands


func decide() -> void:
	var target := nearest_foe()
	if target != null:
		attack_or_approach(target)


# ---------- Public battlefield information ----------

func W(card_units: float) -> float:
	return CardSpatial3D.card_distance_to_world(card_units)


func foes() -> Array[CombatUnit3D]:
	return sys.enemies_of(unit)


func friends() -> Array[CombatUnit3D]:
	return sys.allies_of(unit, false)


func nearest_foe() -> CombatUnit3D:
	return sys.nearest(cursor, foes())


func gap(target: Node3D) -> float:
	return CombatGeometry.flat_distance(cursor, target.global_position)


func toward(point: Vector3) -> Vector3:
	return CombatGeometry.flat_direction(cursor, point)


## Shared focus so a group commits to one hero. Falls back to the nearest foe.
func focus(note: StringName) -> CombatUnit3D:
	var noted := sys.ai_notes.get(note) as CombatUnit3D
	if is_instance_valid(noted) and noted.is_alive():
		return noted
	var chosen := nearest_foe()
	if chosen != null:
		sys.ai_notes[note] = chosen
	return chosen


func announce(key: StringName, value: Variant) -> void:
	sys.ai_notes[key] = value


func allies_with_kit(script_name: String) -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	for ally in friends():
		var ally_kit := sys.get_kit(ally)
		if ally_kit != null and (ally_kit.get_script() as Script).resource_path.get_file() == script_name:
			result.append(ally)
	return result


# ---------- Cards ----------

func card(card_id: String) -> CardData:
	return state.find_card(card_id)


func has_primary() -> bool:
	for command in commands:
		if command.card_data.action_timing == CardData.ActionTiming.PRIMARY:
			return true
	return false


func can_use(card_data: CardData) -> bool:
	if card_data == null or commands.size() >= ActionBeatPlan.MAX_PLANNED_COMMANDS:
		return false
	if card_data.action_timing == CardData.ActionTiming.PRIMARY and has_primary():
		return false
	return sys.get_plan_rejection(unit, card_data, commands).is_empty()


func ready(card_id: String) -> bool:
	return can_use(card(card_id))


func use_dir(card_data: CardData, at: Vector3) -> bool:
	if not can_use(card_data):
		return false
	var aims: Array[Dictionary] = [{"type": "direction", "direction": toward(at), "raw": at}]
	commands.append(AbilityCommands.build(sys, card_data, unit, cursor, aims))
	return true


func use_point(card_data: CardData, at: Vector3) -> bool:
	if not can_use(card_data):
		return false
	var reach := card_data.move_distance if bool(card_data.ability_params.get("moves_caster", false)) else card_data.range_distance
	var point := CombatGeometry.clamp_point(cursor, at, W(reach))
	point.y = cursor.y
	var aims: Array[Dictionary] = [{"type": "position", "point": point, "raw": at, "direction": toward(at)}]
	var command := AbilityCommands.build(sys, card_data, unit, cursor, aims)
	commands.append(command)
	if command.extra_data.has("predicted_end"):
		cursor = command.extra_data["predicted_end"]
	return true


## Multi-stage cards (two directions, point + direction).
func use_aims(card_data: CardData, aims: Array[Dictionary]) -> bool:
	if not can_use(card_data):
		return false
	var command := AbilityCommands.build(sys, card_data, unit, cursor, aims)
	commands.append(command)
	if command.extra_data.has("predicted_end"):
		cursor = command.extra_data["predicted_end"]
	return true


func use_none(card_data: CardData) -> bool:
	if not can_use(card_data):
		return false
	var aims: Array[Dictionary] = []
	var command := AbilityCommands.build(sys, card_data, unit, cursor, aims)
	var facing := nearest_foe()
	if facing != null:
		command.set_aim_intent_3d(cursor, facing.global_position)
		command.set_direction_target_3d(toward(facing.global_position))
	commands.append(command)
	if command.extra_data.has("predicted_end"):
		cursor = command.extra_data["predicted_end"]
	return true


func use_attack(target: CombatUnit3D) -> bool:
	if not can_use(state.attack_card):
		return false
	commands.append(AbilityCommands.attack_command(state.attack_card, unit, target))
	return true


func use_basic_move(at: Vector3) -> bool:
	if not can_use(state.move_card) or CombatGeometry.flat_distance(cursor, at) < 0.15:
		return false
	var command := AbilityCommands.move_command(state.move_card, unit, cursor, at)
	commands.append(command)
	cursor = command.target_position_3d
	return true


## Point `keep` world units short of the target along the line from cursor.
func point_near(target: Node3D, keep: float) -> Vector3:
	var distance := gap(target)
	if distance <= keep:
		return cursor
	return cursor + toward(target.global_position) * (distance - keep)


func point_away(from: Vector3, distance: float) -> Vector3:
	return cursor + CombatGeometry.flat_direction(from, cursor, Vector3.RIGHT) * distance


func attack_range() -> float:
	return W(state.definition.attack_range)


## Basic attack when in reach, otherwise walk into reach.
func attack_or_approach(target: CombatUnit3D, keep_ratio: float = 0.85) -> void:
	if gap(target) <= attack_range() * 0.97:
		use_attack(target)
	else:
		use_basic_move(point_near(target, attack_range() * keep_ratio))

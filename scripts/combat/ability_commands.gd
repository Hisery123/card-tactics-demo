class_name AbilityCommands
extends RefCounted
## Builds CardCommands for ability cards. The player aiming flow, the enemy AI
## and the tests all go through here so a command means the same everywhere.
##
## aims: one entry per aiming stage, {type, point, raw, direction}.

static func build(sys: AbilitySystem, card: CardData, caster: Node3D, origin: Vector3, aims: Array[Dictionary]) -> CardCommand:
	var command := CardCommand.create(card, caster, 0)
	command.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	command.planned_origin_3d = origin
	var aim := to_aim(aims)
	if not aims.is_empty() and str(aims[0].get("type", "none")) != "none":
		var first := aims[0]
		var direction: Vector3 = first.get("direction", Vector3.ZERO)
		var raw: Vector3 = first.get("raw", first.get("point", origin + direction))
		command.set_aim_intent_3d(origin, raw)
		if first.has("point"):
			command.set_position_target_3d(first["point"])
		if command.aim_direction_3d.length() > 0.001:
			command.set_direction_target_3d(command.aim_direction_3d)
		elif direction.length() > 0.001:
			command.set_direction_target_3d(direction)
			command.aim_direction_3d = CombatGeometry.flat(direction).normalized()
	if aims.size() > 1:
		if aims[1].has("direction"):
			command.extra_data["aim2_direction"] = aims[1]["direction"]
		if aims[1].has("point"):
			command.extra_data["aim2_point"] = aims[1]["point"]
	var kit := sys.get_kit(caster) if sys != null else null
	if kit != null:
		var predicted: Variant = kit.predict_end(card, origin, aim)
		if predicted != null:
			command.extra_data["predicted_end"] = predicted
	command.set_frozen_aim({
		"active": true,
		"planning_origin_3d": origin,
		"aim_direction_3d": command.aim_direction_3d,
		"aim_requested_distance": command.aim_requested_distance,
	})
	return command


## Flattens stage results into the aim dictionary kits use for previews.
static func to_aim(aims: Array[Dictionary]) -> Dictionary:
	var aim := {}
	if aims.size() > 0:
		for key: String in ["point", "direction", "raw"]:
			if aims[0].has(key):
				aim[key] = aims[0][key]
	if aims.size() > 1:
		if aims[1].has("point"):
			aim["point2"] = aims[1]["point"]
		if aims[1].has("direction"):
			aim["direction2"] = aims[1]["direction"]
	return aim


## Aiming stages of a card: explicit `aim` list or one stage from its targeting type.
static func stages_of(card: CardData) -> Array[Dictionary]:
	var stages: Array[Dictionary] = []
	if card.ability_params.has("aim"):
		stages.assign(card.ability_params["aim"])
		return stages
	match card.targeting_type:
		CardData.TargetingType.POSITION, CardData.TargetingType.AREA:
			var reach := float(card.ability_params.get("aim_range", 0.0))
			if reach <= 0.0:
				reach = card.move_distance if bool(card.ability_params.get("moves_caster", false)) else card.range_distance
			stages.append({"type": "position", "range": reach})
		CardData.TargetingType.DIRECTION:
			stages.append({"type": "direction"})
	return stages


static func move_command(card: CardData, caster: Node3D, origin: Vector3, destination: Vector3) -> CardCommand:
	var limit := CardSpatial3D.card_distance_to_world(card.move_distance)
	var planned := CombatGeometry.clamp_point(origin, destination, limit)
	planned.y = origin.y
	var command := CardCommand.create(card, caster, 0)
	command.set_aim_intent_3d(origin, destination)
	command.set_position_target_3d(planned)
	command.set_frozen_aim({"active": true, "planning_origin_3d": origin, "target_position_3d": planned})
	return command


static func attack_command(card: CardData, caster: Node3D, target: Node3D) -> CardCommand:
	var command := CardCommand.create(card, caster, 0)
	command.set_unit_target(target)
	command.spatial_mode = CardCommand.SpatialMode.SPACE_3D
	command.set_frozen_aim({"active": true, "target_unit": target})
	return command

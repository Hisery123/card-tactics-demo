class_name AbilitySystem
extends Node
## Runtime rules shared by every class and enemy kit.
##
## The battle manager and resolver call into this node through a handful of
## optional hooks; when the node is absent (legacy battles) nothing changes.
## Kits (UnitKit subclasses) describe *what* a card does using the shared
## primitives here: shots, dashes, area strikes, damage over time, cooldowns,
## cross-round battlefield objects and delayed events.

const RANGED_ATTACK_MIN := 300.0

signal state_changed
signal unit_message(unit: Node3D, text: String, kind: StringName)
signal roster_changed
signal idle_changed

@export var resolver_path: NodePath = NodePath("../CardEffectResolver3D")
@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")
## Length of one action beat used for "0.2 beat" style design delays.
@export var beat_seconds: float = 1.0
## Card units per second for shots that do not define their own speed.
@export var default_shot_speed: float = 1400.0
@export var default_shot_width: float = 60.0
## Body radius of a combatant in card units (matches the capsule collider).
@export var unit_radius: float = 27.5
@export var projectile_scene: PackedScene = preload("res://scenes/projectile_3d.tscn")
@export var basic_move_card: CardData = preload("res://cards/basic_move.tres")
@export var basic_attack_card: CardData = preload("res://cards/basic_attack.tres")
## Creates summoned units: func(definition, world_position, summoner) -> CombatUnit3D
var unit_factory: Callable

var round_index: int = 1
var states: Dictionary = {}
var objects: Array[BattlefieldObject] = []
var resolver: CardEffectResolver3D
var manager: BattleManager25D

## Shared notes the enemy AIs leave for each other while planning one round
## (focus target, announced intents). Public battlefield information only.
var ai_notes: Dictionary = {}

var _busy: int = 0
var _damage_tags: Dictionary = {}
var _object_root: Node3D
var _labels: Dictionary = {}


func _ready() -> void:
	resolver = get_node_or_null(resolver_path) as CardEffectResolver3D
	manager = get_node_or_null(battle_manager_path) as BattleManager25D
	_object_root = Node3D.new()
	_object_root.name = "BattlefieldObjects"
	add_child(_object_root)
	state_changed.connect(_refresh_unit_labels)
	_prepare_states.call_deferred()


func _exit_tree() -> void:
	# State and kit reference each other; break the cycle so nothing outlives
	# the battle scene.
	for state: CombatUnitState in states.values():
		if state.kit != null:
			state.kit.release()
		state.kit = null
		state.unit = null
	states.clear()
	objects.clear()
	ai_notes.clear()


func _prepare_states() -> void:
	for unit in all_units(false):
		get_state(unit)
	state_changed.emit()


# ---------- Units ----------

func all_units(alive_only: bool = true) -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	if manager == null:
		return result
	for unit in manager.player_combatants:
		if is_instance_valid(unit) and (not alive_only or unit.is_alive()):
			result.append(unit)
	for unit in manager.enemy_combatants:
		if is_instance_valid(unit) and (not alive_only or unit.is_alive()):
			result.append(unit)
	return result


func enemies_of(unit: Node) -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	for other in all_units():
		if other.get_team_id() != int(unit.call("get_team_id")):
			result.append(other)
	return result


func allies_of(unit: Node, include_self: bool = true) -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	for other in all_units():
		if other.get_team_id() == int(unit.call("get_team_id")) and (include_self or other != unit):
			result.append(other)
	return result


func get_state(unit: Node) -> CombatUnitState:
	if states.has(unit):
		return states[unit]
	var body := unit as CombatUnit3D
	if body == null:
		return null
	var state := CombatUnitState.new()
	state.unit = body
	state.definition = body.definition
	states[body] = state
	var kit_script: Script = null
	if state.definition != null:
		kit_script = state.definition.kit_script
		state.move_card = basic_move_card.duplicate() as CardData
		state.move_card.move_distance = state.definition.move_distance
		state.move_card.description = "移动到指定位置，最远 %s 米。" % _meters(state.definition.move_distance)
		state.attack_card = basic_attack_card.duplicate() as CardData
		state.attack_card.damage = state.definition.attack_damage
		state.attack_card.range_distance = state.definition.attack_range
		if state.definition.attack_range >= RANGED_ATTACK_MIN:
			# 远程普攻不播放近战挥砍。
			state.attack_card.cast_vfx = &""
		state.attack_card.description = "锁定一名敌人。本拍内目标进入 %s 米射程即命中，造成 %d 点伤害。" % [
			_meters(state.definition.attack_range), state.definition.attack_damage,
		]
	state.kit = (kit_script.new() if kit_script != null else UnitKit.new()) as UnitKit
	state.kit.sys = self
	state.kit.unit = body
	state.kit.state = state
	state.kit.setup()
	if not body.died.is_connected(_on_unit_died):
		body.died.connect(_on_unit_died.bind(body))
	return state


func get_kit(unit: Node) -> UnitKit:
	var state := get_state(unit)
	return null if state == null else state.kit


func get_hand(unit: Node) -> Array[CardData]:
	var state := get_state(unit)
	return ([] as Array[CardData]) if state == null else state.get_hand()


func cu(card_units: float) -> float:
	return CardSpatial3D.card_distance_to_world(card_units)


func body_pad() -> float:
	return cu(unit_radius)


func units_in(shape: Dictionary, candidates: Array[CombatUnit3D], pad: float = -1.0) -> Array[CombatUnit3D]:
	var result: Array[CombatUnit3D] = []
	var actual_pad := body_pad() if pad < 0.0 else pad
	for unit in candidates:
		if unit.is_alive() and CombatGeometry.contains(shape, unit.global_position, actual_pad):
			result.append(unit)
	return result


func nearest(origin: Vector3, candidates: Array[CombatUnit3D]) -> CombatUnit3D:
	var best: CombatUnit3D = null
	var best_distance := INF
	for unit in candidates:
		var distance := CombatGeometry.flat_distance(origin, unit.global_position)
		if distance < best_distance:
			best = unit
			best_distance = distance
	return best


# ---------- Planning ----------

func get_cooldown_left(unit: Node, card: CardData) -> int:
	var state := get_state(unit)
	if state == null or card == null or not state.cooldown_until.has(card.card_id):
		return 0
	return maxi(int(state.cooldown_until[card.card_id]) - round_index + 1, 0)


func get_plan_rejection(unit: Node, card: CardData, planned: Array[CardCommand]) -> String:
	var state := get_state(unit)
	if state == null or card == null or card.effect_type != CardData.EffectType.ABILITY:
		return ""
	var left := get_cooldown_left(unit, card)
	if left > 0:
		return "%s 休整中，还需 %d 轮。" % [card.display_name, left]
	for command in planned:
		if command != null and command.card_data != null and command.card_data.card_id == card.card_id:
			return "每张专属牌每轮只能使用一次。"
	return state.kit.plan_rejection(card, planned)


## Short text for the card face: cooldown or a kit note ("第二式", "魔能不足").
func get_card_note(unit: Node, card: CardData) -> String:
	var state := get_state(unit)
	if state == null or card == null:
		return ""
	var left := get_cooldown_left(unit, card)
	if left > 0:
		return "休 %d" % left
	return state.kit.card_note(card)


# ---------- Execution ----------

func supports(command: CardCommand) -> bool:
	return (
		command != null and command.card_data != null
		and command.card_data.effect_type == CardData.EffectType.ABILITY
		and get_state(command.caster) != null
	)


static func is_offensive(card: CardData) -> bool:
	if card == null:
		return false
	var fallback := card.damage > 0 or card.control_effect != CardData.ControlEffect.NONE
	return bool(card.ability_params.get("offensive", fallback))


## Called by the resolver right before any command starts executing.
func notify_command_started(command: CardCommand) -> void:
	if command == null or not is_instance_valid(command.caster):
		return
	var actor := command.caster as CombatUnit3D
	var actor_state := get_state(actor)
	if actor == null or actor_state == null or not actor_state.kit.is_offensive(command):
		return
	var origin := actor.global_position
	for state: CombatUnitState in states.values():
		if is_instance_valid(state.unit) and state.unit.is_alive():
			state.kit.on_offensive_action_started(actor, command, origin)


func execute(command: CardCommand) -> void:
	var state := get_state(command.caster)
	var card := command.card_data
	command.begin_resolving()
	if card.cooldown_rounds > 0:
		state.cooldown_until[card.card_id] = round_index + card.cooldown_rounds
	# Presentation only: which character action accompanies this card.
	command.extra_data["animation"] = state.kit.animation_for(command)
	if not bool(card.ability_params.get("silent_cast", false)):
		resolver.presentation_requested.emit(&"cast", command, command.caster, (command.caster as Node3D).global_position)
	state_changed.emit()
	await state.kit.execute(command)
	if command.state == CardCommand.CommandState.RESOLVING:
		command.resolve()
	state_changed.emit()


# ---------- Damage, healing, statuses ----------

func deal_damage(source: Node, target: Node, amount: int, command: CardCommand, tags: Dictionary = {}) -> void:
	if amount <= 0 or not is_instance_valid(target) or not bool(target.call("is_alive")):
		return
	_damage_tags = tags.duplicate()
	_damage_tags["source"] = source
	_damage_tags["explicit"] = true
	resolver.damage_requested.emit(target, amount, command)
	_damage_tags = {}


## Single mitigation point. The battle manager passes every damage request
## (legacy cards included) through here before queuing it for beat end.
func modify_incoming_damage(target: Node, amount: int, command: CardCommand) -> int:
	var tags := _damage_tags if not _damage_tags.is_empty() else _derive_tags(target, command)
	var source := tags.get("source") as Node
	var target_state := get_state(target)
	if target_state == null:
		return amount
	var source_state := get_state(source) if is_instance_valid(source) else null
	if bool(tags.get("basic_attack", false)) and source_state != null:
		source_state.kit.on_basic_attack_hit(target as CombatUnit3D, command)
	var remaining := target_state.kit.modify_incoming(amount, source, tags)
	if remaining > 0 and target_state.protection > 0:
		var absorbed := mini(target_state.protection, remaining)
		target_state.protection -= absorbed
		remaining -= absorbed
		unit_message.emit(target, "保护 -%d" % absorbed, &"shield")
	if source_state != null and not bool(tags.get("dot", false)):
		source_state.kit.on_damage_dealt(target as CombatUnit3D, remaining, command, tags)
		if not bool(tags.get("bonus", false)):
			for ally in allies_of(source, false):
				get_state(ally).kit.on_ally_damage_dealt(source as CombatUnit3D, target as CombatUnit3D, command, tags)
	state_changed.emit()
	return remaining


func _derive_tags(target: Node, command: CardCommand) -> Dictionary:
	var tags := {}
	if command == null or command.card_data == null:
		return tags
	tags["source"] = command.caster
	var card := command.card_data
	if card.effect_type == CardData.EffectType.LOCKED_ATTACK:
		tags["basic_attack"] = true
		if card.range_distance >= RANGED_ATTACK_MIN and is_instance_valid(command.caster):
			tags["direct_shot"] = true
			tags["shot_origin"] = (command.caster as Node3D).global_position
			tags["direction"] = CombatGeometry.flat_direction(
				(command.caster as Node3D).global_position, (target as Node3D).global_position
			)
	elif card.effect_type == CardData.EffectType.PROJECTILE:
		tags["direct_shot"] = true
		tags["direction"] = command.get_aim_direction_3d()
	return tags


func heal(target: CombatUnit3D, amount: int) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.heal(amount)


## Damage over time: ticks at the end of the following `ticks` beats.
## Same id refreshes; different ids coexist.
func apply_dot(target: CombatUnit3D, id: StringName, label: String, damage: int, ticks: int, source: Node) -> void:
	var state := get_state(target)
	if state == null or not target.is_alive():
		return
	var entry := {"damage": damage, "ticks": ticks, "fresh": true, "label": label, "source": source}
	var existing: Dictionary = state.dots.get(id, {})
	if not existing.is_empty() and not bool(existing["fresh"]):
		# 同名刷新：旧效果本拍末照常跳一次，之后按新的持续时间计算。
		entry["ticks"] = ticks + 1
		entry["fresh"] = false
	state.dots[id] = entry
	unit_message.emit(target, label, &"status")
	state_changed.emit()


func apply_slow(target: CombatUnit3D, percent: float) -> void:
	if is_instance_valid(target):
		target.apply_beat_move_speed_multiplier(1.0 - clampf(percent / 100.0, 0.0, 0.99))
		state_changed.emit()


func add_protection(target: CombatUnit3D, amount: int, expires_round: int) -> void:
	var state := get_state(target)
	if state == null:
		return
	state.protection = maxi(state.protection, 0) + amount
	state.protection_expires_round = expires_round
	unit_message.emit(target, "保护 +%d" % amount, &"shield")
	state_changed.emit()


## Asks the target's kit whether a "skip next command" control is ignored.
func try_block_skip(target: Node, source: Node) -> bool:
	var state := get_state(target)
	if state == null or not state.kit.blocks_skip(source):
		return false
	unit_message.emit(target, "免疫控制", &"shield")
	return true


# ---------- Shots, dashes, timing ----------

## spec: range, width, speed (card units), pierce, pierce_after (world), vfx.
## on_hit(target: CombatUnit3D, info: Dictionary) runs once per body.
func launch_shot(command: CardCommand, origin: Vector3, direction: Vector3, spec: Dictionary, on_hit: Callable) -> Projectile3D:
	var caster := command.caster as CombatUnit3D
	var projectile := projectile_scene.instantiate() as Projectile3D
	var card := command.card_data
	projectile.presentation_style = spec.get("vfx", card.projectile_vfx)
	projectile.damage = 0
	projectile.speed = cu(float(spec.get("speed", card.projectile_speed if card.projectile_speed > 0.0 else default_shot_speed)))
	projectile.max_distance = cu(float(spec.get("range", card.range_distance)))
	projectile.width = cu(float(spec.get("width", card.projectile_width if card.projectile_width > 0.0 else default_shot_width)))
	projectile.pierce = bool(spec.get("pierce", false))
	projectile.pierce_after_distance = float(spec.get("pierce_after", -1.0))
	projectile.source = caster
	projectile.source_team_id = caster.get_team_id()
	projectile.collision_mask = 2 if projectile.source_team_id == CombatantTeams3D.ENEMY else 4
	caster.get_parent().add_child(projectile)
	resolver.active_projectiles.append(projectile)
	var flat_direction := CombatGeometry.flat(direction).normalized()
	projectile.hit.connect(func(target: Node) -> void:
		resolver.presentation_requested.emit(&"projectile_contact", command, target as Node3D, (target as Node3D).global_position)
		on_hit.call(target as CombatUnit3D, {
			"distance": projectile.get_travelled_distance(),
			"direction": flat_direction,
			"origin": origin,
			"projectile": projectile,
		})
	)
	projectile.finished.connect(func() -> void:
		resolver.active_projectiles.erase(projectile)
		if projectile.hit_bodies.is_empty() and not bool(spec.get("quiet_miss", false)):
			unit_message.emit(caster, "%s 落空" % card.display_name, &"miss")
		resolver.active_blocking_effect_finished.emit()
	, CONNECT_ONE_SHOT)
	projectile.launch(origin, flat_direction)
	return projectile


func wait_projectile(projectile: Projectile3D) -> void:
	if is_instance_valid(projectile) and not projectile.has_finished:
		await projectile.finished


func move_unit(unit: CombatUnit3D, destination: Vector3, speed: float = -1.0) -> void:
	await unit.execute_move_effect(destination, cu(speed) if speed > 0.0 else -1.0)


## Straight dash that stops at the first enemy body touched. Returns that
## enemy or null when the dash ended without contact.
func dash(unit: CombatUnit3D, destination: Vector3, speed: float, width: float) -> CombatUnit3D:
	var reach := cu(width) * 0.5 + body_pad()
	var started := unit.move_to_world_position(destination, cu(speed))
	var generation := unit.movement_generation
	while true:
		for enemy in enemies_of(unit):
			if CombatGeometry.flat_distance(unit.global_position, enemy.global_position) <= reach:
				unit.stop_movement()
				return enemy
		if not started or not unit.is_moving or generation != unit.movement_generation:
			break
		await get_tree().physics_frame
	return null


func wait_seconds(seconds: float) -> void:
	await get_tree().create_timer(maxf(seconds, 0.01), false, true).timeout


func wait_beats(beats: float) -> void:
	await wait_seconds(beats * beat_seconds)


## Shows a telegraph for the wind-up, then returns. The caller hit-tests after.
func windup(shapes: Array, beats: float, color: Color = Color(1.0, 0.35, 0.25)) -> void:
	flash_shapes(shapes, color, beats * beat_seconds)
	await wait_beats(beats)


func flash_shapes(shapes: Array, color: Color, seconds: float) -> void:
	for shape: Dictionary in shapes:
		var node := ShapeVisual3D.build(shape, color)
		_object_root.add_child(node)
		var tween := node.create_tween()
		tween.tween_interval(maxf(seconds, 0.05))
		tween.tween_callback(node.queue_free)


## Runs a delayed effect the beat must wait for (bell toll, sapling chase).
func track(coroutine: Callable) -> void:
	_busy += 1
	await coroutine.call()
	_busy -= 1
	idle_changed.emit()


func is_idle() -> bool:
	return _busy <= 0


func wait_until_idle() -> void:
	while _busy > 0:
		await idle_changed


func message(unit: Node3D, text: String, kind: StringName = &"info") -> void:
	unit_message.emit(unit, text, kind)


# ---------- Battlefield objects ----------

func spawn_object(kind: StringName, owner_unit: CombatUnit3D, world_position: Vector3, expires_round: int, data: Dictionary = {}, active_from_round: int = 0) -> BattlefieldObject:
	var object := BattlefieldObject.new()
	object.kind = kind
	object.owner_unit = owner_unit
	object.expires_round = expires_round
	object.active_from_round = active_from_round
	object.created_round = round_index
	object.data = data
	_object_root.add_child(object)
	object.global_position = world_position
	objects.append(object)
	state_changed.emit()
	return object


func remove_object(object: BattlefieldObject) -> void:
	if object == null or not objects.has(object):
		return
	objects.erase(object)
	if is_instance_valid(object):
		object.queue_free()
	state_changed.emit()


func objects_of(owner_unit: Node, kind: StringName) -> Array[BattlefieldObject]:
	var result: Array[BattlefieldObject] = []
	for object in objects:
		if object.owner_unit == owner_unit and object.kind == kind:
			result.append(object)
	return result


func objects_of_kind(kind: StringName) -> Array[BattlefieldObject]:
	var result: Array[BattlefieldObject] = []
	for object in objects:
		if object.kind == kind:
			result.append(object)
	return result


# ---------- Summons ----------

func summon(definition: CombatantDefinition, world_position: Vector3, summoner: CombatUnit3D) -> CombatUnit3D:
	if not unit_factory.is_valid():
		return null
	var unit := unit_factory.call(definition, world_position, summoner) as CombatUnit3D
	if unit != null:
		get_state(unit)
		roster_changed.emit()
		state_changed.emit()
	return unit


# ---------- Round and beat hooks (called by BattleManager25D) ----------

func _physics_process(_delta: float) -> void:
	if manager == null or not manager.get_is_resolving():
		return
	for state: CombatUnitState in states.values():
		if state.kit.wants_tick and is_instance_valid(state.unit) and state.unit.is_alive():
			state.kit.on_physics_tick()


func begin_round() -> void:
	for state: CombatUnitState in states.values():
		state.round_flags.clear()
		if is_instance_valid(state.unit):
			state.unit.move_speed_bonus_multiplier = 1.0
	for state: CombatUnitState in states.values():
		if is_instance_valid(state.unit) and state.unit.is_alive():
			state.kit.on_round_start()
	state_changed.emit()


func beat_end_before_damage() -> void:
	for state: CombatUnitState in states.values():
		if not is_instance_valid(state.unit) or not state.unit.is_alive():
			continue
		state.kit.on_beat_end_before_damage()
		for id: StringName in state.dots.keys():
			var dot: Dictionary = state.dots[id]
			if bool(dot["fresh"]):
				dot["fresh"] = false
				continue
			deal_damage(dot.get("source") as Node, state.unit, int(dot["damage"]), null, {"dot": true, "dot_id": id})
			dot["ticks"] = int(dot["ticks"]) - 1
			if int(dot["ticks"]) <= 0:
				state.dots.erase(id)


func beat_end_after_damage() -> void:
	for state: CombatUnitState in states.values():
		state.beat_flags.clear()
		if is_instance_valid(state.unit) and state.unit.is_alive():
			state.kit.on_beat_end_after_damage()
	state_changed.emit()


func end_round() -> void:
	for state: CombatUnitState in states.values():
		if is_instance_valid(state.unit) and state.unit.is_alive():
			state.kit.on_round_end()
		if state.protection > 0 and round_index >= state.protection_expires_round:
			state.protection = 0
	for object in objects.duplicate():
		var owner_alive: bool = is_instance_valid(object.owner_unit) and object.owner_unit.is_alive()
		if not owner_alive or (object.expires_round > 0 and round_index >= object.expires_round):
			if owner_alive:
				get_state(object.owner_unit).kit.on_object_expired(object)
			remove_object(object)
	round_index += 1
	ai_notes.clear()
	state_changed.emit()


func _on_unit_died(unit: CombatUnit3D) -> void:
	for object in objects.duplicate():
		if object.owner_unit == unit:
			remove_object(object)
	for state: CombatUnitState in states.values():
		if state.unit != unit and is_instance_valid(state.unit) and state.unit.is_alive():
			state.kit.on_unit_died(unit)
	state_changed.emit()


# ---------- Read-only views for the HUD ----------

## Entries of {id, label, text, tooltip}; text is a short chip for the HUD.
func get_status_entries(unit: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var state := states.get(unit) as CombatUnitState
	if state == null:
		return result
	for id: StringName in state.dots:
		var dot: Dictionary = state.dots[id]
		result.append({
			"id": id, "label": dot["label"],
			"text": "%s×%d" % [dot["label"], int(dot["ticks"])],
			"tooltip": "%s：接下来 %d 个拍末各受 %d 点伤害。" % [dot["label"], int(dot["ticks"]), int(dot["damage"])],
		})
	if state.protection > 0:
		result.append({
			"id": &"protection", "label": "保护", "text": "保护%d" % state.protection,
			"tooltip": "保护：抵消接下来 %d 点伤害。" % state.protection,
		})
	if state.unit.beat_movement_locked:
		result.append({"id": &"root", "label": "缠绕", "text": "缠绕", "tooltip": "缠绕：本拍无法继续移动。"})
	result.append_array(state.kit.status_entries())
	return result


## Passive and resource rules of a unit, for HUD tooltips.
func get_rules_text(unit: Node) -> String:
	var state := states.get(unit) as CombatUnitState
	if state == null or state.definition == null:
		return ""
	var lines: PackedStringArray = [state.definition.summary]
	for passive in state.definition.passives:
		lines.append("【%s】%s" % [passive.get("name", ""), passive.get("text", "")])
	return "\n".join(lines)


func get_resource_text(unit: Node) -> String:
	var state := states.get(unit) as CombatUnitState
	return "" if state == null else state.kit.resource_text()


func _refresh_unit_labels() -> void:
	for unit: CombatUnit3D in states.keys():
		if not is_instance_valid(unit):
			continue
		var label := _labels.get(unit) as Label3D
		if label == null:
			label = ShapeVisual3D.label("", Color(1.0, 0.92, 0.6), 2.95, 30)
			label.pixel_size = 0.0065
			label.name = "CombatStateLabel3D"
			unit.add_child(label)
			_labels[unit] = label
		var parts: PackedStringArray = [unit.combatant_label]
		var resource_text := get_resource_text(unit)
		if not resource_text.is_empty():
			parts.append(resource_text)
		for entry in get_status_entries(unit):
			parts.append(str(entry["text"]))
		label.text = "  ".join(parts)
		label.visible = unit.is_alive()


func _meters(card_units: float) -> String:
	return String.num(card_units / 100.0, 2).trim_suffix("0").trim_suffix("0").trim_suffix(".") if fmod(card_units, 100.0) != 0.0 else str(int(card_units / 100.0))

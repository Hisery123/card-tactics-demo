class_name CombatAnimationDirector
extends Node
## Plays character animations in response to what the battle already reports.
##
## It only listens (resolver presentation stages, health and death signals) and
## calls CharacterVisual3D; it never feeds anything back into combat, so hit
## detection, movement, damage and beat timing are unaffected.

@export var resolver_path: NodePath = NodePath("../CardEffectResolver3D")
@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")
## Dead units are hidden by combat logic; their visual is kept in the scene so
## the death animation and the body stay visible.
@export var keep_bodies: bool = true

var _last_health: Dictionary = {}


func _ready() -> void:
	var resolver := get_node_or_null(resolver_path)
	if resolver != null and resolver.has_signal(&"presentation_requested"):
		resolver.connect(&"presentation_requested", _on_presentation)
	var manager := get_node_or_null(battle_manager_path)
	if manager == null:
		return
	var combatants: Array = []
	combatants.append_array(manager.get("player_combatants"))
	combatants.append_array(manager.get("enemy_combatants"))
	for combatant: Node3D in combatants:
		register_unit(combatant)


## Also called for units that join mid-battle (summons).
func register_unit(combatant: Node3D) -> void:
	if _last_health.has(combatant):
		return
	_last_health[combatant] = int(combatant.call("get_current_hp"))
	combatant.connect("health_changed", _on_health_changed.bind(combatant))
	combatant.connect("died", _on_died.bind(combatant))


static func find_visual(actor: Node) -> CharacterVisual3D:
	if actor == null:
		return null
	for child in actor.get_children():
		if child is CharacterVisual3D:
			return child as CharacterVisual3D
	return null


func _on_presentation(stage: StringName, command: CardCommand, target: Node3D, origin: Vector3) -> void:
	if command == null or not is_instance_valid(command.caster):
		return
	var visual := find_visual(command.caster)
	if visual == null:
		return
	match stage:
		&"attack":
			if is_instance_valid(target):
				visual.face_direction(target.global_position - origin)
			visual.play_attack()
		&"cast":
			# Ability cards may name a model-specific action; "none" keeps the
			# locomotion animation (dashes, steps).
			var action := str(command.extra_data.get("animation", ""))
			if action == "none":
				return
			var direction := command.get_flat_direction_3d() if command.has_direction else Vector3.ZERO
			if direction.length_squared() <= 0.0001 and command.has_target_position:
				direction = command.get_target_position_3d() - origin
			visual.face_direction(direction)
			if not visual.play_action(action):
				visual.play_cast()
		&"blink_out":
			visual.play_cast()


func _on_health_changed(current: int, _maximum: int, combatant: Node3D) -> void:
	var previous := int(_last_health.get(combatant, current))
	_last_health[combatant] = current
	if current < previous and current > 0:
		var visual := find_visual(combatant)
		if visual != null:
			visual.play_hit()


func _on_died(combatant: Node3D) -> void:
	var visual := find_visual(combatant)
	if visual == null:
		return
	if keep_bodies and combatant.get_parent() != null:
		visual.reparent(combatant.get_parent(), true)
	visual.play_death()

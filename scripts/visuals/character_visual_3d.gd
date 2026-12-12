class_name CharacterVisual3D
extends Node3D
## Generic character presentation: animation states, facing, materials and gear.
##
## Visual only. The parent actor (a CharacterBody3D with `is_moving`, `velocity`
## and optionally `current_move_speed_multiplier`) stays the authority for
## movement, collision and combat. This node only reads that state:
##   not moving            -> Idle
##   moving                -> Run
##   moving while slowed   -> Walk
## One-shot actions (attack, cast, hit) are requested from outside (see
## CombatAnimationDirector) and return to locomotion when they finish. Death
## plays once and holds its last frame.
##
## Any model works if its AnimationPlayer has animations matching the hints
## below; missing states are skipped silently, so models can be upgraded
## animation by animation.

signal action_finished(state: StringName)

@export_category("Animations")
@export var idle_animation_hint: String = "Idle"
@export var walk_animation_hint: String = "Walk"
@export var run_animation_hint: String = "Run"
@export var attack_animation_hint: String = "Attack"
@export var cast_animation_hint: String = "Cast"
@export var hit_animation_hint: String = "Hit"
@export var death_animation_hint: String = "Death"
## Scenes whose AnimationPlayer animations are merged into this model (same
## skeleton), e.g. an animation-only GLB exported from Blender.
@export var extra_animation_scenes: Array[PackedScene] = []
@export_range(0.0, 0.5, 0.01) var blend_time: float = 0.12
@export_range(0.1, 3.0, 0.05) var run_speed_scale: float = 1.0
@export_range(0.1, 3.0, 0.05) var walk_speed_scale: float = 1.0

@export_category("Model")
# Imported models face +Z in Godot; -Z is the conventional forward.
@export_range(-180.0, 180.0, 1.0) var model_forward_yaw_offset_degrees: float = 180.0
@export var turn_speed_radians: float = 14.0
## Optional scene to borrow materials from (a rigged derivative exported
## without textures reuses the materials of its base model).
## Lifts the shaded side of the model with a little of its own albedo, so it
## stays readable under the steep battle camera when the sun is behind it.
@export_range(0.0, 1.0, 0.05) var fill_light: float = 0.0
@export var material_source_scene: PackedScene
@export var loadout: CharacterLoadout

const LOOPING_STATES: Array[StringName] = [&"idle", &"walk", &"run"]

var _animation_player: AnimationPlayer
var _skeleton: Skeleton3D
var _resolved_animations: Dictionary = {}
var _current_state: StringName = &""
var _one_shot_active: bool = false
var _dead: bool = false
var _last_facing_direction: Vector3 = Vector3.FORWARD


func _ready() -> void:
	_animation_player = _find_first(self, "AnimationPlayer") as AnimationPlayer
	_skeleton = _find_first(self, "Skeleton3D") as Skeleton3D
	_prepare_materials()
	_apply_loadout()
	if _animation_player == null:
		push_warning("%s could not find an AnimationPlayer in its model." % name)
		return
	_merge_extra_animations()
	_resolve_animation_states()
	for state in LOOPING_STATES:
		_set_looping(state, true)
	_animation_player.animation_finished.connect(_on_animation_finished)
	play_idle()


func _physics_process(delta: float) -> void:
	var actor := get_parent() as CharacterBody3D
	if actor == null or _dead:
		return
	var moving := bool(actor.get("is_moving"))
	if moving:
		_update_facing(actor, delta)
	if _one_shot_active:
		return
	if not moving:
		play_idle()
		return
	var multiplier: Variant = actor.get("current_move_speed_multiplier")
	if multiplier != null and float(multiplier) < 0.999 and has_state(&"walk"):
		play_walk()
	elif not play_run():
		play_walk()


# ---------------------------------------------------------------- public API
func has_state(state: StringName) -> bool:
	return _resolved_animations.has(state)


func get_current_state() -> StringName:
	return _current_state


func is_dead() -> bool:
	return _dead


func play_idle() -> bool:
	return _play_state(&"idle")


func play_walk() -> bool:
	return _play_state(&"walk", walk_speed_scale)


func play_run() -> bool:
	return _play_state(&"run", run_speed_scale)


func play_attack() -> bool:
	return _play_one_shot(&"attack")


func play_cast() -> bool:
	return _play_one_shot(&"cast")


func play_hit() -> bool:
	return _play_one_shot(&"hit")


## Plays a model-specific one-shot (e.g. "PowerShot", "Pounce") by animation
## name. Returns false when this model has no such animation, so callers can
## fall back to the generic attack / cast.
func play_action(action: String) -> bool:
	if action.is_empty() or _animation_player == null:
		return false
	var state := StringName("action:" + action.to_lower())
	if not _resolved_animations.has(state):
		var resolved := _find_exact_animation(action)
		if resolved.is_empty():
			return false
		_resolved_animations[state] = StringName(resolved)
		var animation := _animation_player.get_animation(resolved)
		if animation != null:
			animation.loop_mode = Animation.LOOP_NONE
	return _play_one_shot(state)


func play_death() -> bool:
	if _dead:
		return true
	_dead = true
	_one_shot_active = false
	return _play_state(&"death", 1.0, true)


## Returns to the living idle state (e.g. when a unit is reused).
func reset_state() -> void:
	_dead = false
	_one_shot_active = false
	_current_state = &""
	play_idle()


## Turns the model to look along a world-space direction.
func face_direction(direction: Vector3, instant: bool = true) -> void:
	direction.y = 0.0
	if direction.length_squared() <= 0.000001:
		return
	_last_facing_direction = direction.normalized()
	var desired := _yaw_for(_last_facing_direction)
	global_rotation.y = desired if instant else lerp_angle(global_rotation.y, desired, 0.5)


## Lists the states this model can play (for tools and tests).
func get_available_states() -> Array[StringName]:
	var states: Array[StringName] = []
	states.assign(_resolved_animations.keys())
	return states


# ------------------------------------------------------------------ internals
func _play_one_shot(state: StringName) -> bool:
	if _dead or not _resolved_animations.has(state) or _animation_player == null:
		return false
	_one_shot_active = true
	_current_state = &""
	return _play_state(state, 1.0, true)


func _play_state(state: StringName, speed: float = 1.0, restart: bool = false) -> bool:
	if _animation_player == null or not _resolved_animations.has(state):
		return false
	if _current_state == state and _animation_player.is_playing() and not restart:
		return true
	var animation_name: StringName = _resolved_animations[state]
	if restart:
		_animation_player.stop()
	_animation_player.play(animation_name, blend_time, speed)
	_current_state = state
	return true


func _on_animation_finished(_animation_name: StringName) -> void:
	var finished := _current_state
	if _one_shot_active:
		_one_shot_active = false
		_current_state = &""
	action_finished.emit(finished)


func _update_facing(actor: CharacterBody3D, delta: float) -> void:
	var direction := Vector3(actor.velocity.x, 0.0, actor.velocity.z)
	if direction.length_squared() <= 0.000001:
		var move_target: Variant = actor.get("target_position")
		if move_target is Vector3:
			direction = Vector3(move_target.x - actor.global_position.x, 0.0, move_target.z - actor.global_position.z)
	if direction.length_squared() <= 0.000001:
		return
	_last_facing_direction = direction.normalized()
	global_rotation.y = lerp_angle(global_rotation.y, _yaw_for(_last_facing_direction), clampf(turn_speed_radians * delta, 0.0, 1.0))


func _yaw_for(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z) + deg_to_rad(model_forward_yaw_offset_degrees)


func _merge_extra_animations() -> void:
	if extra_animation_scenes.is_empty():
		return
	var library := _animation_player.get_animation_library(&"")
	if library == null:
		library = AnimationLibrary.new()
		_animation_player.add_animation_library(&"", library)
	else:
		# Imported libraries are shared between instances; copy before adding to it.
		library = library.duplicate()
		_animation_player.remove_animation_library(&"")
		_animation_player.add_animation_library(&"", library)
	for scene in extra_animation_scenes:
		if scene == null:
			continue
		var source := scene.instantiate()
		var source_player := _find_first(source, "AnimationPlayer") as AnimationPlayer
		if source_player != null:
			for animation_name in source_player.get_animation_list():
				if not library.has_animation(animation_name):
					library.add_animation(animation_name, source_player.get_animation(animation_name))
		source.free()


func _resolve_animation_states() -> void:
	for entry: Array in [[&"idle", idle_animation_hint], [&"walk", walk_animation_hint], [&"run", run_animation_hint],
			[&"attack", attack_animation_hint], [&"cast", cast_animation_hint], [&"hit", hit_animation_hint], [&"death", death_animation_hint]]:
		var resolved := _find_animation_name(str(entry[1]))
		if not resolved.is_empty():
			_resolved_animations[entry[0]] = StringName(resolved)
		elif entry[0] == &"idle":
			push_warning("%s could not resolve its idle animation: %s" % [name, entry[1]])


func _find_animation_name(hint: String) -> String:
	if _animation_player == null or hint.is_empty():
		return ""
	var normalized_hint := _normalize_animation_name(hint)
	var partial_match := ""
	for animation_name in _animation_player.get_animation_list():
		var full_name := String(animation_name)
		var leaf_name := full_name.get_slice("/", full_name.get_slice_count("/") - 1)
		leaf_name = leaf_name.get_slice(":", leaf_name.get_slice_count(":") - 1)
		var normalized_full := _normalize_animation_name(full_name)
		var normalized_leaf := _normalize_animation_name(leaf_name)
		if normalized_full == normalized_hint or normalized_leaf == normalized_hint:
			return full_name
		if partial_match.is_empty() and (normalized_full.contains(normalized_hint) or normalized_leaf.contains(normalized_hint)):
			partial_match = full_name
	return partial_match


func _find_exact_animation(action: String) -> String:
	var wanted := _normalize_animation_name(action)
	for animation_name in _animation_player.get_animation_list():
		var full_name := String(animation_name)
		var leaf_name := full_name.get_slice("/", full_name.get_slice_count("/") - 1)
		if _normalize_animation_name(leaf_name) == wanted:
			return full_name
	return ""


func _normalize_animation_name(value: String) -> String:
	return value.to_lower().replace("_", "").replace("-", "").replace(" ", "")


func _set_looping(state: StringName, looping: bool) -> void:
	if not _resolved_animations.has(state):
		return
	var animation := _animation_player.get_animation(_resolved_animations[state])
	if animation != null:
		animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE


func _find_first(node: Node, type_name: String) -> Node:
	var found := node.find_children("*", type_name, true, false)
	return found[0] if not found.is_empty() else null


func _prepare_materials() -> void:
	var source_materials: Array[Material] = []
	if material_source_scene != null:
		var source := material_source_scene.instantiate()
		for mesh_node in source.find_children("*", "MeshInstance3D", true, false):
			var source_mesh := (mesh_node as MeshInstance3D).mesh
			for surface in range(source_mesh.get_surface_count()):
				source_materials.append(source_mesh.surface_get_material(surface))
		source.free()
	var tint := loadout.tint if loadout != null else Color.WHITE
	var material_index := 0
	for mesh_node in find_children("*", "MeshInstance3D", true, false):
		var mesh_instance := mesh_node as MeshInstance3D
		if mesh_instance.mesh == null or mesh_instance.get_parent() is BoneAttachment3D:
			continue
		for surface in range(mesh_instance.mesh.get_surface_count()):
			var base: Material = mesh_instance.get_active_material(surface)
			if not source_materials.is_empty():
				base = source_materials[mini(material_index, source_materials.size() - 1)]
			material_index += 1
			if base is BaseMaterial3D:
				# Duplicate the wrapper only; textures stay shared between characters.
				var material := base.duplicate() as BaseMaterial3D
				material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				material.albedo_color = material.albedo_color * tint
				if fill_light > 0.0 and material.albedo_texture != null:
					material.emission_enabled = true
					material.emission = Color.WHITE
					material.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
					material.emission_texture = material.albedo_texture
					material.emission_energy_multiplier = fill_light
				mesh_instance.set_surface_override_material(surface, material)


func _apply_loadout() -> void:
	if loadout == null:
		return
	scale *= loadout.body_scale
	if _skeleton == null:
		return
	for attachment in loadout.attachments:
		if attachment == null or attachment.scene == null:
			continue
		if _skeleton.find_bone(attachment.bone_name) < 0:
			push_warning("%s: loadout bone '%s' not found." % [name, attachment.bone_name])
			continue
		var holder := BoneAttachment3D.new()
		holder.name = "Gear_%s" % attachment.scene.resource_path.get_file().get_basename()
		holder.bone_name = attachment.bone_name
		_skeleton.add_child(holder)
		var gear := attachment.scene.instantiate() as Node3D
		holder.add_child(gear)
		gear.position = attachment.position
		gear.rotation_degrees = attachment.rotation_degrees
		gear.scale = Vector3.ONE * attachment.scale

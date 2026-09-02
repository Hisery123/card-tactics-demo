class_name BardVisual3D
extends Node3D

## Visual-only adapter for the imported Bard scene. The CharacterBody3D parent
## remains the authority for movement, collision, targeting, and combat.

@export var idle_animation_hint: String = "CT_Bard_Idle_v04"
@export var walk_animation_hint: String = "CT_Bard_Walk_v05"
@export var run_animation_hint: String = "run"
@export var attack_animation_hint: String = "attack"
@export var cast_animation_hint: String = "cast"
@export var hit_animation_hint: String = "hit"
@export var death_animation_hint: String = "death"
# The imported Bard mesh visually faces the opposite direction from Godot's
# conventional -Z model forward. Keep this correction isolated to the visual.
@export_range(-180.0, 180.0, 1.0) var model_forward_yaw_offset_degrees: float = 180.0
@export var turn_speed_radians: float = 14.0

var _animation_player: AnimationPlayer
var _resolved_animations: Dictionary = {}
var _current_state: StringName = &""
var _last_facing_direction: Vector3 = Vector3.FORWARD


func _ready() -> void:
	_enable_high_quality_material_filtering(self)
	_animation_player = _find_animation_player(self)
	if _animation_player == null:
		push_warning("BardVisual3D could not find an AnimationPlayer in the imported GLB.")
		return

	_resolve_animation_states()
	_set_looping(&"idle", true)
	_set_looping(&"walk", true)
	_set_looping(&"run", true)
	play_idle()


func _physics_process(delta: float) -> void:
	var actor := get_parent() as CharacterBody3D
	if actor == null:
		return

	var moving := bool(actor.get("is_moving"))
	if moving:
		_update_facing(actor, delta)
		play_walk()
	else:
		play_idle()


func play_idle() -> bool:
	return _play_state(&"idle")


func play_walk() -> bool:
	return _play_state(&"walk")


func play_run() -> bool:
	return _play_state(&"run")


func play_attack() -> bool:
	return _play_state(&"attack")


func play_cast() -> bool:
	return _play_state(&"cast")


func play_hit() -> bool:
	return _play_state(&"hit")


func play_death() -> bool:
	return _play_state(&"death")


func _play_state(state: StringName) -> bool:
	if _animation_player == null or not _resolved_animations.has(state):
		return false
	if _current_state == state and _animation_player.is_playing():
		return true

	var animation_name: StringName = _resolved_animations[state]
	_animation_player.play(animation_name)
	_current_state = state
	return true


func _update_facing(actor: CharacterBody3D, delta: float) -> void:
	var direction := Vector3(actor.velocity.x, 0.0, actor.velocity.z)
	if direction.length_squared() <= 0.000001:
		var move_target: Variant = actor.get("target_position")
		if move_target is Vector3:
			direction = Vector3(
				move_target.x - actor.global_position.x,
				0.0,
				move_target.z - actor.global_position.z
			)
	if direction.length_squared() <= 0.000001:
		return

	_last_facing_direction = direction.normalized()
	# Godot's conventional model forward is -Z. Any Blender import correction is
	# isolated to this visual node through model_forward_yaw_offset_degrees.
	var desired_yaw := atan2(
		-_last_facing_direction.x,
		-_last_facing_direction.z
	) + deg_to_rad(model_forward_yaw_offset_degrees)
	rotation.y = lerp_angle(
		rotation.y,
		desired_yaw,
		clampf(turn_speed_radians * delta, 0.0, 1.0)
	)


func _resolve_animation_states() -> void:
	_resolve_state(&"idle", idle_animation_hint)
	_resolve_state(&"walk", walk_animation_hint)
	_resolve_state(&"run", run_animation_hint)
	_resolve_state(&"attack", attack_animation_hint)
	_resolve_state(&"cast", cast_animation_hint)
	_resolve_state(&"hit", hit_animation_hint)
	_resolve_state(&"death", death_animation_hint)


func _resolve_state(state: StringName, hint: String) -> void:
	var resolved := _find_animation_name(hint)
	if not resolved.is_empty():
		_resolved_animations[state] = StringName(resolved)
	elif state == &"idle" or state == &"walk":
		push_warning("BardVisual3D could not resolve required animation: %s" % hint)


func _find_animation_name(hint: String) -> String:
	if _animation_player == null:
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
		if partial_match.is_empty() and (
			normalized_full.contains(normalized_hint)
			or normalized_leaf.contains(normalized_hint)
		):
			partial_match = full_name
	return partial_match


func _normalize_animation_name(value: String) -> String:
	return value.to_lower().replace("_", "").replace("-", "").replace(" ", "")


func _set_looping(state: StringName, looping: bool) -> void:
	if _animation_player == null or not _resolved_animations.has(state):
		return
	var animation := _animation_player.get_animation(_resolved_animations[state])
	if animation != null:
		animation.loop_mode = Animation.LOOP_LINEAR if looping else Animation.LOOP_NONE


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null


func _enable_high_quality_material_filtering(node: Node) -> void:
	if node is MeshInstance3D:
		var mesh_instance := node as MeshInstance3D
		if mesh_instance.mesh != null:
			for surface_index in range(mesh_instance.mesh.get_surface_count()):
				var source_material := mesh_instance.get_active_material(surface_index)
				if source_material is BaseMaterial3D:
					# Duplicate only the material wrapper. Texture resources remain shared,
					# while this Bard can use anisotropic filtering without changing other GLBs.
					var material := source_material.duplicate() as BaseMaterial3D
					material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mesh_instance.set_surface_override_material(surface_index, material)
	for child in node.get_children():
		_enable_high_quality_material_filtering(child)

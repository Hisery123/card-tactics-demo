class_name OcclusionFader
extends Node
## Fades tall decoration props that stand between the camera and the party, so
## the characters stay visible under the fixed exploration camera. Visual only.

@export var props_root_path: NodePath = NodePath("../Props")
@export var target_path: NodePath
## Props whose id contains one of these are tall enough to hide a character.
@export var tall_prop_keywords: PackedStringArray = PackedStringArray(["pine_a", "pine_b", "broadleaf", "tree", "rock_a", "cliff_rock", "cave_rock", "crystal_cluster_a", "stone_pillar", "tent", "stalagmites"])
@export_range(0.5, 6.0, 0.1) var corridor_radius: float = 2.4
## Opacity of a faded prop. (GeometryInstance3D.transparency is not available
## in the Compatibility renderer, so a translucent override material is used.)
@export_range(0.0, 1.0, 0.05) var faded_opacity: float = 0.2
@export var check_interval: float = 0.12

var _tall_props: Array[Node3D] = []
var _faded: Dictionary = {}
var _timer: float = 0.0
var _collected: bool = false
var _fade_material: StandardMaterial3D


func _ready() -> void:
	_fade_material = StandardMaterial3D.new()
	_fade_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fade_material.vertex_color_use_as_albedo = true
	_fade_material.albedo_color = Color(1.0, 1.0, 1.0, faded_opacity)
	_fade_material.roughness = 1.0


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = check_interval
	if not _collected:
		_collect()
	var camera := get_viewport().get_camera_3d()
	var target := get_node_or_null(target_path) as Node3D
	if camera == null or target == null or not target.is_visible_in_tree():
		_restore_all()
		return
	var from := Vector2(target.global_position.x, target.global_position.z)
	var to := Vector2(camera.global_position.x, camera.global_position.z)
	var segment := to - from
	var length := segment.length()
	if length < 0.01:
		return
	var direction := segment / length
	# Only the part of the sight line near the ground can be blocked by props.
	var reach := minf(length, 9.0)
	for prop in _tall_props:
		var offset := Vector2(prop.global_position.x, prop.global_position.z) - from
		var along := offset.dot(direction)
		var blocks := along > 0.8 and along < reach and absf(offset.cross(direction)) < corridor_radius * maxf(prop.scale.x, 1.0)
		if blocks != _faded.has(prop):
			_set_faded(prop, blocks)


func _collect() -> void:
	var root := get_node_or_null(props_root_path)
	var generated := root.get_node_or_null("GeneratedProps") if root != null else null
	if generated == null:
		return
	_collected = true
	for child in generated.get_children():
		var prop_id := str(child.get_meta(&"prop_id", ""))
		for keyword in tall_prop_keywords:
			if prop_id.contains(keyword):
				_tall_props.append(child as Node3D)
				break


func _set_faded(prop: Node3D, faded: bool) -> void:
	if faded:
		_faded[prop] = true
	else:
		_faded.erase(prop)
	for mesh in prop.find_children("*", "MeshInstance3D", true, false):
		if (mesh as MeshInstance3D).name != "LightPool":
			(mesh as MeshInstance3D).material_override = _fade_material if faded else null
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if faded else GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _restore_all() -> void:
	for prop: Node3D in _faded.keys():
		_set_faded(prop, false)

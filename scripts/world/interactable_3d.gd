class_name Interactable3D
extends StaticBody3D

@export var interaction_name: String = "Interactable"
@export var stable_id: StringName
## Sound cue played when the party uses this interactable.
@export var interact_sfx: StringName = &"interact"

var highlight_material := StandardMaterial3D.new()
var model_mesh: MeshInstance3D
## Optional child nodes shown while the interactable is available / used up
## (e.g. closed and opened chest). Without them the legacy single mesh is used.
var available_visual: Node3D
var used_visual: Node3D


func _ready() -> void:
	model_mesh = get_node_or_null("MeshInstance3D") as MeshInstance3D
	available_visual = get_node_or_null("AvailableVisual") as Node3D
	used_visual = get_node_or_null("UsedVisual") as Node3D
	highlight_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	highlight_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	highlight_material.albedo_color = Color(1.0, 0.9, 0.3, 0.28)
	highlight_material.emission_enabled = true
	highlight_material.emission = Color(1.0, 0.72, 0.12)
	highlight_material.emission_energy_multiplier = 0.5
	_refresh_availability_visual()


func is_available() -> bool:
	return true


func interact(_actor: PartyAvatar3D) -> void:
	pass


func get_interaction_prompt() -> String:
	return interaction_name if is_available() else "%s（已完成）" % interaction_name


func set_highlighted(enabled: bool) -> void:
	var overlay: Material = highlight_material if enabled else null
	if model_mesh != null:
		model_mesh.material_overlay = overlay
	for visual in [available_visual, used_visual]:
		if visual == null:
			continue
		for mesh in visual.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_overlay = overlay


func _refresh_availability_visual() -> void:
	var available := is_available()
	if available_visual != null:
		available_visual.visible = available
		if used_visual != null:
			used_visual.visible = not available
		return
	if model_mesh != null:
		model_mesh.scale.y = 1.0 if available else 0.55

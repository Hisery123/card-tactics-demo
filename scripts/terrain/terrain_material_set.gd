@tool
class_name TerrainMaterialSet
extends Resource

const MAX_LAYERS := 4

@export var blend_shader: Shader
## Keep the serialized container Resource-typed. Godot can reload these .tres
## files before custom script classes are registered; strict script TypedArrays
## fail during that window even when every element is otherwise valid.
@export var layers: Array[Resource] = []
@export_range(0.25, 8.0, 0.05) var blend_sharpness: float = 1.15
@export_range(0.0, 1.0, 0.01) var ao_light_affect: float = 0.35


func create_shader_material() -> ShaderMaterial:
	if blend_shader == null:
		push_error("TerrainMaterialSet requires a blend_shader.")
		return null
	var material := ShaderMaterial.new()
	material.shader = blend_shader
	material.set_shader_parameter(&"blend_sharpness", blend_sharpness)
	material.set_shader_parameter(&"terrain_ao_light_affect", ao_light_affect)
	for layer_resource in layers:
		var layer := layer_resource as TerrainMaterialLayer
		if layer == null:
			continue
		if layer.blend_channel < 0 or layer.blend_channel >= MAX_LAYERS:
			push_warning("Terrain layer %s uses unsupported channel %d." % [layer.layer_id, layer.blend_channel])
			continue
		_apply_layer(material, layer)
	return material


func get_channel_for_token(token: String) -> int:
	var normalized_token := token.to_upper()
	for layer_resource in layers:
		var layer := layer_resource as TerrainMaterialLayer
		if layer != null and layer.terrain_token.to_upper() == normalized_token:
			return layer.blend_channel
	return -1


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if blend_shader == null:
		errors.append("Terrain material set has no blend shader.")
	if layers.size() > MAX_LAYERS:
		errors.append("A single terrain pass supports at most %d layers." % MAX_LAYERS)
	var used_channels: Array[int] = []
	var used_tokens := PackedStringArray()
	for layer_resource in layers:
		var layer := layer_resource as TerrainMaterialLayer
		if layer == null:
			errors.append("Terrain material set contains a null layer.")
			continue
		if used_channels.has(layer.blend_channel):
			errors.append("Blend channel %d is assigned more than once." % layer.blend_channel)
		used_channels.append(layer.blend_channel)
		var token := layer.terrain_token.to_upper()
		if used_tokens.has(token):
			errors.append("Terrain token %s is assigned more than once." % token)
		used_tokens.append(token)
		if not layer.is_complete():
			errors.append("Terrain layer %s has incomplete PBR textures." % layer.layer_id)
	return errors


func _apply_layer(material: ShaderMaterial, layer: TerrainMaterialLayer) -> void:
	var prefix := "layer%d_" % layer.blend_channel
	material.set_shader_parameter(prefix + "base_color", layer.base_color)
	material.set_shader_parameter(prefix + "normal", layer.normal_map)
	material.set_shader_parameter(prefix + "roughness", layer.roughness_map)
	material.set_shader_parameter(prefix + "metallic", layer.metallic_map)
	material.set_shader_parameter(prefix + "ao", layer.ao_map)
	material.set_shader_parameter(prefix + "tint", layer.tint)
	material.set_shader_parameter(prefix + "uv_scale", layer.uv_tiles_per_meter)
	material.set_shader_parameter(prefix + "normal_strength", layer.normal_strength)

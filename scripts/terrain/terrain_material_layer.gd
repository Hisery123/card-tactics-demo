@tool
extends Resource
class_name TerrainMaterialLayer

## One reusable PBR surface. Four layers can be blended in a single terrain pass
## through the mesh COLOR RGBA channels.
@export var layer_id: StringName
@export_range(0, 3, 1) var blend_channel: int = 0
@export var terrain_token: String = "G"
@export var base_color: Texture2D
@export var normal_map: Texture2D
@export var roughness_map: Texture2D
@export var metallic_map: Texture2D
@export var ao_map: Texture2D
@export var tint: Color = Color.WHITE
@export_range(0.01, 16.0, 0.01) var uv_tiles_per_meter: float = 0.5
@export_range(0.0, 2.0, 0.01) var normal_strength: float = 1.0


func is_complete() -> bool:
	return (
		base_color != null
		and normal_map != null
		and roughness_map != null
		and metallic_map != null
		and ao_map != null
	)

class_name TerrainPropDefinition
extends Resource

enum AssetStatus {
	PLACEHOLDER,
	VERTICAL_SLICE,
	PRODUCTION,
}

enum CollisionPolicy {
	NONE,
	SIMPLE_PROXY,
	CUSTOM,
}

@export var prop_id: StringName
@export var scene: PackedScene
@export var asset_status: AssetStatus = AssetStatus.PLACEHOLDER
@export var asset_version: StringName = &"v001"
@export_file("*.blend", "*.glb", "*.gltf") var source_asset_path: String
@export var tags: PackedStringArray = PackedStringArray()
@export var footprint_cells: Vector2i = Vector2i.ONE
@export var blocks_movement := false
@export var collision_policy: CollisionPolicy = CollisionPolicy.NONE
@export var receives_decals := true
@export var casts_shadow := true
@export var editor_color := Color.WHITE

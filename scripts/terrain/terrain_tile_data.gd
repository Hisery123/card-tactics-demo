class_name TerrainTileData
extends Resource

enum TileCategory {
	BASE,
	TRANSITION,
	PATH,
	EDGE,
	OVERLAY,
}

enum SurfaceType {
	GRASS,
	DIRT,
	PATH,
	VOID,
}

enum TileShape {
	BASE,
	STRAIGHT,
	CORNER_IN,
	CORNER_OUT,
	CURVE,
	CROSS,
	END,
}

@export var tile_id: StringName
@export var scene: PackedScene
@export var category: TileCategory = TileCategory.BASE
@export var surface: SurfaceType = SurfaceType.GRASS
@export var shape: TileShape = TileShape.BASE
@export var tags: PackedStringArray = PackedStringArray()
@export var allowed_rotations: PackedInt32Array = PackedInt32Array([0, 1, 2, 3])
@export_range(0.01, 100.0, 0.01) var selection_weight: float = 1.0
@export var walkable: bool = true


func supports_rotation(quarter_turns: int) -> bool:
	return allowed_rotations.has(posmod(quarter_turns, 4))


func has_all_tags(required_tags: PackedStringArray) -> bool:
	for required_tag in required_tags:
		if not tags.has(required_tag):
			return false
	return true

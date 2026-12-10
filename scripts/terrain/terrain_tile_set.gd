class_name TerrainTileSet
extends Resource

## Resource-typed serialization avoids Godot script-class reload failures in .tres.
## Every entry is validated/cast to TerrainTileData at the API boundary.
@export var tiles: Array[Resource] = []


func find_candidates(
		category: TerrainTileData.TileCategory,
		surface: TerrainTileData.SurfaceType,
		shape: TerrainTileData.TileShape,
		required_tags: PackedStringArray = PackedStringArray()
	) -> Array[TerrainTileData]:
	var candidates: Array[TerrainTileData] = []
	for tile_resource in tiles:
		var tile := tile_resource as TerrainTileData
		if tile == null or tile.scene == null:
			continue
		if tile.category != category or tile.surface != surface or tile.shape != shape:
			continue
		if not tile.has_all_tags(required_tags):
			continue
		candidates.append(tile)
	return candidates


func choose_deterministic(
		candidates: Array[TerrainTileData],
		cell: Vector2i,
		map_seed: int
	) -> TerrainTileData:
	if candidates.is_empty():
		return null
	var total_weight := 0.0
	for tile in candidates:
		total_weight += tile.selection_weight
	if total_weight <= 0.0:
		return candidates[0]

	var hash_value := hash(Vector3i(cell.x, cell.y, map_seed))
	var normalized := float(posmod(hash_value, 100000)) / 100000.0
	var target := normalized * total_weight
	for tile in candidates:
		target -= tile.selection_weight
		if target <= 0.0:
			return tile
	return candidates.back()

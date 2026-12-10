@tool
class_name TerrainPropMapData
extends Resource

@export var map_id: StringName
## Serialized as Resource to remain stable while custom classes reload.
@export var placements: Array[Resource] = []


func validate(terrain_map: TerrainMapData) -> PackedStringArray:
	var errors := PackedStringArray()
	for index in range(placements.size()):
		var placement := placements[index] as TerrainPropPlacement
		if placement == null or placement.definition == null or placement.definition.scene == null:
			errors.append("Prop placement %d has no complete definition." % index)
			continue
		if terrain_map == null or not terrain_map.is_valid_cell(placement.cell):
			errors.append("Prop placement %d is outside the terrain map." % index)
		elif terrain_map.get_token(placement.cell) == "V":
			errors.append("Prop placement %d is located on a void cell." % index)
	return errors

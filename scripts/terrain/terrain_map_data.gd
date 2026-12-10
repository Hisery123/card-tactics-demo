@tool
class_name TerrainMapData
extends Resource

## Semantic cells used by TerrainMapBuilder.
## G = grass, D = dirt, P = path, V = void/outside.
@export var map_id: StringName
@export_range(0.25, 16.0, 0.25) var cell_size: float = 2.0
@export var rows: PackedStringArray = PackedStringArray()
@export var allowed_tokens: PackedStringArray = PackedStringArray(["G", "D", "P", "V"])
## Optional comma-separated height rows. Empty means a flat map at Y=0.
@export var height_rows: PackedStringArray = PackedStringArray()
@export var seed: int = 1


func get_width() -> int:
	var width := 0
	for row in rows:
		width = maxi(width, row.length())
	return width


func get_height() -> int:
	return rows.size()


func is_valid_cell(cell: Vector2i) -> bool:
	return cell.y >= 0 and cell.y < rows.size() and cell.x >= 0 and cell.x < rows[cell.y].length()


func get_token(cell: Vector2i) -> String:
	if not is_valid_cell(cell):
		return "V"
	return rows[cell.y].substr(cell.x, 1).to_upper()


func get_cell_height(cell: Vector2i) -> float:
	if not is_valid_cell(cell) or height_rows.is_empty() or cell.y >= height_rows.size():
		return 0.0
	var values := height_rows[cell.y].split(",", false)
	if cell.x >= values.size() or not values[cell.x].strip_edges().is_valid_float():
		return 0.0
	return values[cell.x].strip_edges().to_float()


func validate_rows() -> PackedStringArray:
	var errors := PackedStringArray()
	if rows.is_empty():
		errors.append("Terrain map has no rows.")
		return errors
	var expected_width := rows[0].length()
	if not height_rows.is_empty() and height_rows.size() != rows.size():
		errors.append("Height row count %d does not match terrain row count %d." % [height_rows.size(), rows.size()])
	for row_index in range(rows.size()):
		if rows[row_index].length() != expected_width:
			errors.append("Row %d has width %d; expected %d." % [row_index, rows[row_index].length(), expected_width])
		for column_index in range(rows[row_index].length()):
			var token := rows[row_index].substr(column_index, 1).to_upper()
			if token not in allowed_tokens:
				errors.append("Unsupported token '%s' at (%d, %d)." % [token, column_index, row_index])
		if not height_rows.is_empty() and row_index < height_rows.size():
			var height_values := height_rows[row_index].split(",", false)
			if height_values.size() != expected_width:
				errors.append("Height row %d has %d values; expected %d." % [row_index, height_values.size(), expected_width])
			for value in height_values:
				if not value.strip_edges().is_valid_float():
					errors.append("Height row %d contains non-numeric value '%s'." % [row_index, value])
	return errors

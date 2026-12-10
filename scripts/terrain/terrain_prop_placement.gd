class_name TerrainPropPlacement
extends Resource

@export var definition: TerrainPropDefinition
@export var cell: Vector2i
@export var local_offset: Vector3
@export_range(0, 3, 1) var quarter_turns := 0
## Extra free rotation on top of quarter_turns, for natural-looking scatter.
@export_range(-180.0, 180.0, 0.1) var yaw_degrees := 0.0
@export_range(0.25, 4.0, 0.01) var uniform_scale := 1.0

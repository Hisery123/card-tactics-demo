class_name TerrainEdgeProfile
extends Resource

@export var material: Material
@export var outer_floor_y: float = -1.2
@export_range(0.0, 0.2, 0.001) var surface_overlap: float = 0.015
@export var generate_outer_boundary: bool = true
@export var generate_height_cliffs: bool = true
@export_range(0.01, 10.0, 0.01) var minimum_cliff_height: float = 0.1

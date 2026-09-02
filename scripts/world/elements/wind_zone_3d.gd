class_name WindZone3D
extends Area3D

@export var gameplay_enabled: bool = false
@export_range(0.1, 3.0, 0.05) var move_speed_multiplier: float = 1.25

# Authoring placeholder. It intentionally does not modify exploration or combat movement yet.

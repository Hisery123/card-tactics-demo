class_name VFXDefinition
extends Resource

@export var id: StringName
@export_enum("burst", "slash", "blink_out", "blink_in", "heal", "buff", "debuff", "ring") var style: String = "burst"
@export var tint := Color(1.0, 0.75, 0.3)
@export_range(0.08, 2.0) var duration: float = 0.25
@export_range(0.1, 3.0) var size: float = 0.75
@export_range(0, 16) var particle_count: int = 7
## Optional authored replacement, implementing play(definition).
@export var scene: PackedScene

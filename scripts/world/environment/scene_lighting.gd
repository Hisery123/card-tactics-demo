class_name SceneLighting
extends WorldEnvironment
## Per-scene lighting knobs that are not part of the Environment resource.

## Strength of the additive light pools under lanterns, fires and crystals.
@export_range(0.0, 2.0, 0.01) var light_pool_strength: float = 1.0


func _enter_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"light_pool_strength", light_pool_strength)

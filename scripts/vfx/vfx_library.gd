class_name VFXLibrary
extends Resource

@export var effects: Array[VFXDefinition] = []
@export var projectiles: Dictionary[StringName, PackedScene] = {}

func find(id: StringName) -> VFXDefinition:
	# Compatibility with the first VFX draft; keep a single resource per effect.
	if id == &"blink_out":
		id = &"blink_depart"
	elif id == &"blink_in":
		id = &"blink_arrive"
	for effect in effects:
		if effect != null and effect.id == id:
			return effect
	return null

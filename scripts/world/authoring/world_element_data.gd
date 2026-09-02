class_name WorldElementData
extends Resource

enum Category {
	TERRAIN_FEATURE,
	PROP,
	INTERACTABLE,
	ENCOUNTER,
	ENEMY,
	UTILITY,
}

@export var id: StringName
@export var display_name: String
@export var category: Category = Category.PROP
@export var scene: PackedScene
@export var default_parent_group: StringName
@export var requires_stable_id: bool = false
@export var allow_rotation: bool = true
@export var allow_scale: bool = false
@export var tags: Array[StringName] = []
@export var default_y_offset: float = 0.0
@export_range(0.0, 100.0, 0.1) var placement_spacing: float = 1.0
@export var random_rotation_supported: bool = false
@export var random_scale_supported: bool = false


func get_category_display_name() -> String:
	match category:
		Category.TERRAIN_FEATURE:
			return "Terrain Features"
		Category.PROP:
			return "Props"
		Category.INTERACTABLE:
			return "Interactables"
		Category.ENCOUNTER:
			return "Encounters"
		Category.ENEMY:
			return "Enemies"
		Category.UTILITY:
			return "Utility"
	return "Unknown"

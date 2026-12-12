class_name CombatantDefinition
extends Resource
## Static description of one class or enemy type. Never mutated at runtime;
## per-battle state lives in CombatUnitState.

@export var unit_id: StringName = &""
@export var display_name: String = ""
@export_multiline var summary: String = ""
@export var is_player_class: bool = false

@export_category("Stats (card units)")
@export_range(1, 999, 1) var max_health: int = 20
@export_range(0, 99, 1) var attack_damage: int = 5
@export_range(0.0, 2000.0, 1.0) var attack_range: float = 210.0
## Maximum distance of the basic move card.
@export_range(0.0, 2000.0, 1.0) var move_distance: float = 260.0
## Card units per second; 250 = 5 world units per second.
@export_range(0.0, 2000.0, 1.0) var move_speed: float = 250.0

@export_category("Kit")
## Script extending UnitKit with this unit's rules.
@export var kit_script: Script
## Script extending UnitBrain (enemies only).
@export var brain_script: Script
## Exclusive ability cards, in hand order.
@export var cards: Array[CardData] = []
## Passive / resource rule texts shown in the UI: [{name, text}].
@export var passives: Array[Dictionary] = []
## Free-form tunables of the kit (resource caps, passive numbers).
@export var kit_params: Dictionary = {}

@export_category("Presentation")
@export var visual_scene: PackedScene
@export var portrait: Texture2D
@export var tint: Color = Color.WHITE
@export var visual_scale: float = 1.0

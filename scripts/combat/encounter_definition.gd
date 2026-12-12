class_name EncounterDefinition
extends Resource
## One enemy line-up for the forest trial.

@export var encounter_id: StringName = &""
@export var display_name: String = ""
@export_multiline var summary: String = ""
@export var enemies: Array[CombatantDefinition] = []

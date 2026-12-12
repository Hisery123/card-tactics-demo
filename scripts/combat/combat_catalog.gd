class_name CombatCatalog
extends Resource
## Index of the classes, enemies and encounters available to the trial.

@export var version: String = ""
@export var classes: Array[CombatantDefinition] = []
@export var enemies: Array[CombatantDefinition] = []
@export var encounters: Array[EncounterDefinition] = []


func find_unit(unit_id: StringName) -> CombatantDefinition:
	for definition in classes + enemies:
		if definition.unit_id == unit_id:
			return definition
	return null


func find_encounter(encounter_id: StringName) -> EncounterDefinition:
	for encounter in encounters:
		if encounter.encounter_id == encounter_id:
			return encounter
	return null

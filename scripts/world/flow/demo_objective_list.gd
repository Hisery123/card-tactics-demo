class_name DemoObjectiveList
extends Resource
## The demo's ordered main objectives plus the totals shown as side goals.

@export var objectives: Array[DemoObjective] = []
@export var total_chests: int = 0
@export var total_ore_nodes: int = 0


func get_current() -> DemoObjective:
	for objective in objectives:
		if objective != null and not objective.is_complete():
			return objective
	return null


func get_completed_count() -> int:
	var count := 0
	for objective in objectives:
		if objective != null and objective.is_complete():
			count += 1
	return count

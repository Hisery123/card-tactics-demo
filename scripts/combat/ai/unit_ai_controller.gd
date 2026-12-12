class_name UnitAIController
extends EnemyAIController3D
## Enemy AI for definition-driven units. The decision logic lives in the
## unit's brain script; this node validates what the brain proposes against
## the same planning rules the player has (two cards, one normal, cooldowns).
##
## Brains see only public battlefield state (positions, health, visible
## objects and statuses) plus what allied AIs announced this round. They are
## never handed the players' planning controllers.

@export var random_seed: int = 20260101

var sys: AbilitySystem
var brain: UnitBrain
var rng := RandomNumberGenerator.new()
## Tests replace the brain's decision with a fixed script: func(brain) -> void.
var scripted_plan: Callable


func _ready() -> void:
	super._ready()
	sys = get_node_or_null("../AbilitySystem") as AbilitySystem
	rng.seed = hash(str(name)) + random_seed


func _exit_tree() -> void:
	if brain != null:
		brain.ai = null
		brain.state = null
		brain.kit = null
		brain.commands.clear()
	brain = null


func plan_round() -> void:
	if plans_locked:
		return
	clear_plans(false)
	if not _is_alive(enemy) or sys == null:
		plans_changed.emit()
		return
	if brain == null:
		var state := sys.get_state(enemy)
		var script: Script = state.definition.brain_script if state.definition != null else null
		brain = (script.new() if script != null else UnitBrain.new()) as UnitBrain
		brain.ai = self
		brain.unit = enemy
		brain.sys = sys
		brain.state = state
		brain.kit = state.kit
	var plan := enemy_beat_plans[0]
	var proposed: Array[CardCommand] = []
	if scripted_plan.is_valid():
		brain.commands = []
		brain.cursor = enemy.global_position
		scripted_plan.call(brain)
		proposed = brain.commands
	else:
		proposed = brain.plan()
	for command in proposed:
		if not _accepts(plan, command):
			continue
		command.commit()
		plan.add_command(command)
	plans_changed.emit()


func _accepts(plan: ActionBeatPlan, command: CardCommand) -> bool:
	if command == null or command.card_data == null:
		return false
	var planned := plan.get_commands()
	if planned.size() >= ActionBeatPlan.MAX_PLANNED_COMMANDS:
		return false
	if command.card_data.action_timing == CardData.ActionTiming.PRIMARY:
		for other in planned:
			if other.card_data.action_timing == CardData.ActionTiming.PRIMARY:
				return false
	return sys.get_plan_rejection(enemy, command.card_data, planned).is_empty()

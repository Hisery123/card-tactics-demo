class_name AbilityPreview3D
extends Node3D
## Draws what an ability card will cover while the player aims it, plus a
## fainter copy for cards already committed this round. The shapes come from
## the unit's kit, i.e. the same functions resolution uses for hit tests.

const AIM_COLOR := Color(0.45, 0.85, 1.0)
const PLANNED_COLOR := Color(1.0, 0.82, 0.4)

@export var targeting_controller_path: NodePath = NodePath("../TargetingController3D")
@export var ability_system_path: NodePath = NodePath("../AbilitySystem")

var sys: AbilitySystem
var targeting: TargetingController3D

var _card: CardData
var _caster: Node3D
var _origin: Vector3
var _prior: Array[Dictionary] = []
var _stage: Dictionary = {}
var _context: Dictionary = {}
var _aim_nodes: Array[Node3D] = []
var _planned_nodes: Array[Node3D] = []


func _ready() -> void:
	sys = get_node_or_null(ability_system_path) as AbilitySystem
	targeting = get_node_or_null(targeting_controller_path) as TargetingController3D
	if targeting != null:
		targeting.aim_state_changed.connect(_on_aim_state_changed)
		targeting.targeting_cancelled.connect(clear_aim)


## Starts previewing one aiming stage. prior holds the finished stages.
func begin(card: CardData, caster: Node3D, origin: Vector3, prior: Array[Dictionary], stage: Dictionary, context: Dictionary) -> void:
	_card = card
	_caster = caster
	_origin = origin
	_prior = prior.duplicate()
	_stage = stage
	_context = context


func clear_aim() -> void:
	_card = null
	_free(_aim_nodes)


## Builds the stage result for the targeting controller's current state.
static func stage_result(stage: Dictionary, state: Dictionary) -> Dictionary:
	var result := {"type": str(stage.get("type", "direction"))}
	result["direction"] = state.get("aim_direction_3d", Vector3.ZERO)
	result["raw"] = state.get("raw_aim_world_position_3d", Vector3.ZERO)
	if result["type"] == "position":
		result["point"] = state.get("effective_target_position_3d", result["raw"])
	return result


func show_planned(caster: Node3D, commands: Array[CardCommand]) -> void:
	_free(_planned_nodes)
	if sys == null or not is_instance_valid(caster):
		return
	var kit := sys.get_kit(caster)
	if kit == null:
		return
	for command in commands:
		if command == null or command.card_data == null or command.card_data.effect_type != CardData.EffectType.ABILITY:
			continue
		var aim: Dictionary = command.extra_data.get("preview_aim", {})
		if aim.is_empty():
			continue
		for shape in kit.preview_shapes(command.card_data, command.planned_origin_3d, aim):
			var node := ShapeVisual3D.build(shape, PLANNED_COLOR, 0.1)
			add_child(node)
			_planned_nodes.append(node)


func _on_aim_state_changed(state: Dictionary) -> void:
	_free(_aim_nodes)
	if _card == null or sys == null or not bool(state.get("active", false)):
		return
	var kit := sys.get_kit(_caster)
	if kit == null:
		return
	var aims := _prior.duplicate()
	aims.append(stage_result(_stage, state))
	var aim := AbilityCommands.to_aim(aims)
	aim.merge(_context)
	for shape in kit.preview_shapes(_card, _origin, aim):
		var node := ShapeVisual3D.build(shape, AIM_COLOR, 0.2)
		add_child(node)
		_aim_nodes.append(node)


func _free(nodes: Array[Node3D]) -> void:
	for node in nodes:
		if is_instance_valid(node):
			node.queue_free()
	nodes.clear()

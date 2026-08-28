class_name BattleManager25D
extends Node


signal battle_state_changed
signal round_rejected(reason: String)

enum BattlePhase {
	PLANNING,
	RESOLVING_BEAT_1,
	RESOLVING_BEAT_2,
}

@export var planning_controller_path: NodePath = NodePath(
	"../PlanningController3D"
)
@export var resolver_path: NodePath = NodePath(
	"../CardEffectResolver3D"
)

@onready var planning_controller: PlanningController3D = get_node(
	planning_controller_path
)
@onready var resolver: CardEffectResolver3D = get_node(resolver_path)

var current_beat_index: int = -1
var is_resolving: bool = false
var current_phase: BattlePhase = BattlePhase.PLANNING
var pending_damage: Dictionary = {}


func _ready() -> void:
	resolver.damage_requested.connect(_on_damage_requested)


func start_round() -> bool:
	if is_resolving or planning_controller.get_planned_command_count() == 0:
		return false
	if _find_unsupported_command() != null:
		round_rejected.emit("2.5D存在尚未支持的卡牌效果")
		return false

	planning_controller.set_planning_locked(true)
	is_resolving = true
	current_beat_index = 0
	current_phase = BattlePhase.RESOLVING_BEAT_1
	battle_state_changed.emit()
	_run_round()
	return true


func _run_round() -> void:
	for beat_index in range(PlanningController3D.BEAT_COUNT):
		current_beat_index = beat_index
		current_phase = (
			BattlePhase.RESOLVING_BEAT_1
			if beat_index == 0
			else BattlePhase.RESOLVING_BEAT_2
		)
		battle_state_changed.emit()
		pending_damage.clear()
		resolver.begin_beat()

		for command in planning_controller.get_beat_commands(beat_index):
			_print_command_start(beat_index, command)
			await resolver.execute_command(command)

		await get_tree().physics_frame
		resolver.end_beat()
		_apply_pending_damage()
		print("[Beat %d] END" % (beat_index + 1))

	_finish_round()


func _on_damage_requested(
	target: Node,
	amount: int,
	_source_command: CardCommand
) -> void:
	if not is_instance_valid(target) or amount <= 0:
		return
	pending_damage[target] = int(pending_damage.get(target, 0)) + amount


func _print_command_start(beat_index: int, command: CardCommand) -> void:
	if (
		command == null
		or command.card_data == null
		or command.card_data.effect_type != CardData.EffectType.MOVE
	):
		return
	var from_position: Variant = null
	if is_instance_valid(command.caster):
		from_position = command.caster.global_position
	print("[Beat %d] START MOVE command=%s from=%s target=%s" % [
		beat_index + 1,
		command.get_display_name(),
		str(from_position),
		str(command.target_position_3d)
	])


func _apply_pending_damage() -> void:
	var damage_snapshot := pending_damage.duplicate()
	pending_damage.clear()
	for target in damage_snapshot:
		if is_instance_valid(target) and target.has_method("take_damage"):
			target.take_damage(int(damage_snapshot[target]))


func _finish_round() -> void:
	planning_controller.clear_resolved_planning()
	planning_controller.set_planning_locked(false)
	is_resolving = false
	current_beat_index = -1
	current_phase = BattlePhase.PLANNING
	battle_state_changed.emit()


func _find_unsupported_command() -> CardCommand:
	for beat_index in range(PlanningController3D.BEAT_COUNT):
		for command in planning_controller.get_beat_commands(beat_index):
			if not resolver.supports_command(command):
				return command
	return null


func get_is_resolving() -> bool:
	return is_resolving


func get_phase_text() -> String:
	match current_phase:
		BattlePhase.RESOLVING_BEAT_1:
			return "结算：行动拍1"
		BattlePhase.RESOLVING_BEAT_2:
			return "结算：行动拍2"
	return "规划"

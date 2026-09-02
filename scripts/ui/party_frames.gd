class_name PartyFrames
extends CanvasLayer

@export var battle_manager_path: NodePath = NodePath("../BattleManager25D")
@export var battle_ui_path: NodePath = NodePath("../BattleUI25D")
@export var entry_scene: PackedScene

@onready var container: VBoxContainer = $Root/Margin/Entries

var battle_manager: BattleManager25D
var battle_ui: BattleUI25D
var entries: Array[PartyFrameEntry] = []


func _ready() -> void:
	battle_manager = get_node(battle_manager_path) as BattleManager25D
	battle_ui = get_node(battle_ui_path) as BattleUI25D
	setup_party(battle_manager.player_combatants)
	battle_ui.selected_combatant_changed.connect(_on_selected_combatant_changed)
	_on_selected_combatant_changed(battle_ui.get_selected_human_combatant())


func setup_party(combatants: Array[Player25D]) -> void:
	for entry in entries:
		entry.queue_free()
	entries.clear()
	for combatant in combatants:
		var entry := entry_scene.instantiate() as PartyFrameEntry
		container.add_child(entry)
		entry.bind_combatant(combatant)
		entry.selection_requested.connect(_on_selection_requested)
		entries.append(entry)


func _on_selected_combatant_changed(combatant: Node3D) -> void:
	for entry in entries:
		var is_selected := entry.combatant == combatant
		entry.set_selected(is_selected)
		if is_instance_valid(entry.combatant):
			var overhead := entry.combatant.get_node_or_null("UnitHealthBar3D") as UnitHealthBar3D
			if overhead != null:
				overhead.set_selected(is_selected)


func _on_selection_requested(combatant: Node3D) -> void:
	if is_instance_valid(battle_ui):
		battle_ui.set_selected_human_combatant(combatant)

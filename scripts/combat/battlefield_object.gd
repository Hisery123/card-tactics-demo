class_name BattlefieldObject
extends Node3D
## A cross-round object on the field (pin, mark, ward band, rope ring, trap,
## sapling, charge sector). Rules live in the owner's kit; this node only
## carries data and its placeholder visual.

var kind: StringName = &""
var owner_unit: CombatUnit3D
## Removed at the end of this round (0 = never).
var expires_round: int = 0
## First round in which the object is live (traps, saplings).
var active_from_round: int = 0
var created_round: int = 0
var data: Dictionary = {}

var _visual_root: Node3D
var _label: Label3D


func set_visuals(nodes: Array[Node3D], label_text: String = "", label_color: Color = Color.WHITE) -> void:
	if _visual_root != null:
		_visual_root.queue_free()
	_visual_root = Node3D.new()
	add_child(_visual_root)
	for node in nodes:
		_visual_root.add_child(node)
	if not label_text.is_empty():
		_label = ShapeVisual3D.label(label_text, label_color)
		_visual_root.add_child(_label)
	else:
		_label = null


func set_label(text: String) -> void:
	if _label != null:
		_label.text = text


func is_active(round_index: int) -> bool:
	return round_index >= active_from_round

class_name TutorialHint
extends Control
## One-time tutorial card. Shown once per new game (tracked in
## WorldState.story_flags) and dismissed with its button.

@export var flag: StringName = &"tutorial_seen"
@export var title: String = "提示"
@export_multiline var body: String = ""
## Block input to what is underneath while the card is open.
@export var modal: bool = false

@onready var title_label: Label = %HintTitle
@onready var body_label: Label = %HintBody
@onready var confirm_button: Button = %HintConfirm
@onready var dim: ColorRect = %HintDim


func _ready() -> void:
	visible = false
	confirm_button.pressed.connect(dismiss)


## Shows the card unless this game has already seen it.
func show_once() -> void:
	if WorldState.story_flags.has(flag):
		return
	title_label.text = title
	body_label.text = body
	dim.visible = modal
	mouse_filter = Control.MOUSE_FILTER_STOP if modal else Control.MOUSE_FILTER_IGNORE
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.25)


func dismiss() -> void:
	if not visible:
		return
	WorldState.story_flags[flag] = true
	visible = false

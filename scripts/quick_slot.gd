class_name QuickSlot
extends Control


var locked: bool = true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_for_response() -> void:
	if locked:
		return
	visible = true


func hide_after_response() -> void:
	visible = false


func set_locked(value: bool) -> void:
	locked = value
	if locked:
		hide_after_response()


func clear() -> void:
	# Future ResponseWindow card display is intentionally not implemented.
	pass

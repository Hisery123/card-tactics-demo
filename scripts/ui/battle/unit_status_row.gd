class_name UnitStatusRow
extends HBoxContainer
## Row of status icons for one combatant. Polls CombatantStatus each frame.

@export var icon_size: float = 18.0

var combatant: Node
var _shown_ids: Array[StringName] = []


func bind_combatant(value: Node) -> void:
	combatant = value
	_shown_ids.clear()
	for child in get_children():
		child.queue_free()


func _process(_delta: float) -> void:
	var statuses := CombatantStatus.read(combatant) if CombatantStatus.is_alive(combatant) else ([] as Array[Dictionary])
	var ids: Array[StringName] = []
	for status in statuses:
		ids.append(StringName("%s|%s" % [status["id"], status.get("text", "")]))
	if ids == _shown_ids:
		return
	_shown_ids = ids
	for child in get_children():
		child.queue_free()
	for status in statuses:
		if status.has("text"):
			var chip := Label.new()
			chip.text = str(status["text"])
			chip.add_theme_font_size_override(&"font_size", 12)
			chip.add_theme_color_override(&"font_color", UIPalette.STATUS)
			chip.tooltip_text = status["tooltip"]
			chip.mouse_filter = Control.MOUSE_FILTER_STOP
			add_child(chip)
			continue
		var icon := TextureRect.new()
		icon.texture = status["icon"]
		icon.custom_minimum_size = Vector2(icon_size, icon_size)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.modulate = UIPalette.STATUS
		icon.tooltip_text = status["tooltip"]
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		add_child(icon)

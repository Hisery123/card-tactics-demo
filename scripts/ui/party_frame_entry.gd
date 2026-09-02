class_name PartyFrameEntry
extends PanelContainer

signal selection_requested(combatant: Node3D)

var combatant: Node3D
var selected: bool = false
var panel_style := StyleBoxFlat.new()

@onready var name_label: Label = $Margin/VBox/NameLabel
@onready var health_bar: ProgressBar = $Margin/VBox/HealthBar
@onready var health_label: Label = $Margin/VBox/HealthLabel


func _ready() -> void:
	panel_style.bg_color = Color(0.025, 0.035, 0.055, 0.92)
	panel_style.border_color = Color(0.18, 0.22, 0.28, 1.0)
	panel_style.set_border_width_all(2)
	panel_style.corner_radius_top_left = 3
	panel_style.corner_radius_top_right = 3
	panel_style.corner_radius_bottom_left = 3
	panel_style.corner_radius_bottom_right = 3
	add_theme_stylebox_override(&"panel", panel_style)
	gui_input.connect(_on_gui_input)


func bind_combatant(value: Node3D) -> void:
	combatant = value
	if combatant == null:
		return
	name_label.text = str(combatant.get("combatant_label"))
	if combatant.has_signal("health_changed"):
		combatant.connect("health_changed", _on_health_changed)
	if combatant.has_signal("died"):
		combatant.connect("died", _on_died)
	var maximum := int(combatant.get("max_health"))
	var current := int(combatant.call("get_current_hp"))
	_on_health_changed(current, maximum)


func set_selected(value: bool) -> void:
	selected = value
	panel_style.bg_color = Color(0.08, 0.16, 0.22, 0.96) if selected else Color(0.025, 0.035, 0.055, 0.92)
	panel_style.border_color = Color(0.25, 0.9, 1.0, 1.0) if selected else Color(0.18, 0.22, 0.28, 1.0)
	name_label.text = "▶ %s" % str(combatant.get("combatant_label")) if selected and is_instance_valid(combatant) else str(combatant.get("combatant_label")) if is_instance_valid(combatant) else ""
	queue_redraw()


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maxf(float(maximum), 1.0)
	health_bar.value = clampf(float(current), 0.0, health_bar.max_value)
	health_label.text = "%d / %d" % [maxi(current, 0), maximum]
	modulate = Color.WHITE if current > 0 else Color(0.45, 0.45, 0.45, 1.0)
	if current <= 0:
		name_label.text = "%s  DEAD" % str(combatant.get("combatant_label"))


func _on_died() -> void:
	_on_health_changed(0, int(combatant.get("max_health")))


func _on_gui_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
		and is_instance_valid(combatant)
		and combatant.has_method("is_alive")
		and bool(combatant.call("is_alive"))
	):
		selection_requested.emit(combatant)

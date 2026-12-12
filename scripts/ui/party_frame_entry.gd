class_name PartyFrameEntry
extends PanelContainer
## One hero plate: portrait, name, health and status icons. Click to select.

signal selection_requested(combatant: Node3D)

var combatant: Node3D
var selected: bool = false
var _health_tween: Tween

@onready var portrait_rect: TextureRect = %Portrait
@onready var name_label: Label = %NameLabel
@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel
@onready var status_row: UnitStatusRow = %StatusRow
@onready var flash: ColorRect = %Flash


func _ready() -> void:
	gui_input.connect(_on_gui_input)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	flash.color.a = 0.0


func bind_combatant(value: Node3D) -> void:
	combatant = value
	if combatant == null:
		return
	name_label.text = str(combatant.get("combatant_label"))
	var portrait := combatant.get("portrait") as Texture2D
	if portrait != null:
		portrait_rect.texture = portrait
	status_row.bind_combatant(combatant)
	var parent := combatant.get_parent()
	var ability_system := parent.get_node_or_null("AbilitySystem") if parent != null else null
	if ability_system != null:
		# 悬停显示职业 / 敌人的被动与资源规则。
		tooltip_text = str(ability_system.call("get_rules_text", combatant))
	if combatant.has_signal("health_changed"):
		combatant.connect("health_changed", _on_health_changed)
	if combatant.has_signal("died"):
		combatant.connect("died", _on_died)
	var maximum := int(combatant.get("max_health"))
	var current := int(combatant.call("get_current_hp"))
	health_bar.max_value = maxf(float(maximum), 1.0)
	health_bar.value = current
	_on_health_changed(current, maximum)


func set_selected(value: bool) -> void:
	selected = value
	theme_type_variation = &"HudPlateSelected" if selected else &"HudPlate"
	name_label.add_theme_color_override(&"font_color", UIPalette.GOLD_BRIGHT if selected else UIPalette.PARCHMENT)


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maxf(float(maximum), 1.0)
	var target := clampf(float(current), 0.0, health_bar.max_value)
	if target < health_bar.value - 0.01:
		flash.color = Color(UIPalette.DAMAGE, 0.45)
		create_tween().tween_property(flash, "color:a", 0.0, 0.45)
	if _health_tween != null and _health_tween.is_valid():
		_health_tween.kill()
	_health_tween = create_tween()
	_health_tween.tween_property(health_bar, "value", target, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	health_label.text = "%d / %d" % [maxi(current, 0), maximum]
	var ratio := target / health_bar.max_value
	var fill := health_bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
	fill.bg_color = UIPalette.HEALTH_ALLY if ratio > 0.35 else UIPalette.HEALTH_LOW
	health_bar.add_theme_stylebox_override(&"fill", fill)
	modulate = Color.WHITE if current > 0 else Color(0.5, 0.5, 0.5, 0.85)
	if current <= 0:
		health_label.text = "倒下"


func _on_died() -> void:
	_on_health_changed(0, int(combatant.get("max_health")))


func _on_gui_input(event: InputEvent) -> void:
	if (
		event is InputEventMouseButton
		and event.button_index == MOUSE_BUTTON_LEFT
		and event.pressed
		and CombatantStatus.is_alive(combatant)
	):
		selection_requested.emit(combatant)

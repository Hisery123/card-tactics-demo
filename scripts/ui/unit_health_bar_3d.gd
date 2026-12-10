class_name UnitHealthBar3D
extends Node3D

const FRIENDLY_COLOR := UIPalette.HEALTH_ALLY
const ENEMY_COLOR := UIPalette.HEALTH_ENEMY
const SELECTED_COLOR := UIPalette.GOLD_BRIGHT

@export var viewport_size: Vector2i = Vector2i(120, 40)
@export var pixel_size: float = 0.0075

var combatant: Node3D
var name_label: Label
var health_bar: ProgressBar
var health_label: Label
var panel: PanelContainer
var panel_style := StyleBoxFlat.new()
var fill_style := StyleBoxFlat.new()
var selected: bool = false
var targeted: bool = false
var health_tween: Tween
var health_initialized: bool = false


func _ready() -> void:
	combatant = get_parent() as Node3D
	_build_viewport_ui()
	_bind_combatant()


func set_selected(value: bool) -> void:
	selected = value
	_refresh_border()


func set_targeted(value: bool) -> void:
	targeted = value
	_refresh_border()


func _build_viewport_ui() -> void:
	var viewport := SubViewport.new()
	viewport.name = "HealthBarViewport"
	viewport.size = viewport_size
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)

	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel_style.bg_color = Color(UIPalette.INK, 0.85)
	panel_style.set_content_margin_all(2)
	panel_style.border_color = Color(0.15, 0.18, 0.22, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.corner_radius_top_left = 2
	panel_style.corner_radius_top_right = 2
	panel_style.corner_radius_bottom_left = 2
	panel_style.corner_radius_bottom_right = 2
	panel.add_theme_stylebox_override(&"panel", panel_style)
	viewport.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override(&"separation", 1)
	panel.add_child(content)
	name_label = Label.new()
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_size_override(&"font_size", 12)
	content.add_child(name_label)
	health_bar = ProgressBar.new()
	health_bar.custom_minimum_size = Vector2(112, 12)
	health_bar.show_percentage = false
	var background := StyleBoxFlat.new()
	background.bg_color = Color(0.08, 0.08, 0.09, 1.0)
	health_bar.add_theme_stylebox_override(&"background", background)
	health_bar.add_theme_stylebox_override(&"fill", fill_style)
	content.add_child(health_bar)
	health_label = Label.new()
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	health_label.add_theme_font_size_override(&"font_size", 10)
	content.add_child(health_label)

	var sprite := Sprite3D.new()
	sprite.name = "HealthBarSprite3D"
	sprite.texture = viewport.get_texture()
	sprite.pixel_size = pixel_size
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	# SubViewport pixels are converted to a compact world-space size by pixel_size.
	# fixed_size would apply an additional screen-space scale and make the HUD enormous.
	sprite.fixed_size = false
	sprite.no_depth_test = true
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)


func _bind_combatant() -> void:
	if combatant == null:
		visible = false
		return
	name_label.text = str(combatant.get("combatant_label"))
	var maximum := int(combatant.get("max_health"))
	var current := maximum
	if combatant.has_method("get_current_hp"):
		current = int(combatant.call("get_current_hp"))
	var team_id := int(combatant.call("get_team_id")) if combatant.has_method("get_team_id") else 0
	fill_style.bg_color = FRIENDLY_COLOR if team_id == CombatantTeams3D.PLAYER else ENEMY_COLOR
	if combatant.has_signal("health_changed"):
		combatant.connect("health_changed", _on_health_changed)
	if combatant.has_signal("died"):
		combatant.connect("died", _on_died)
	_on_health_changed(current, maximum)


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maxf(float(maximum), 1.0)
	var next_value := clampf(float(current), 0.0, health_bar.max_value)
	if health_tween != null:
		health_tween.kill()
	if health_initialized:
		health_tween = create_tween()
		health_tween.tween_property(health_bar, "value", next_value, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		health_bar.value = next_value
		health_initialized = true
	health_label.text = "%d / %d" % [maxi(current, 0), maximum]
	visible = current > 0


func _on_died() -> void:
	visible = false


func _refresh_border() -> void:
	panel_style.border_color = SELECTED_COLOR if selected else Color(1.0, 0.45, 0.22, 1.0) if targeted else Color(0.15, 0.18, 0.22, 1.0)
	panel_style.set_border_width_all(2 if selected or targeted else 1)
	panel.queue_redraw()

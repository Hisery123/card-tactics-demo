class_name EnemyIntentEntry
extends PanelContainer
## One enemy plate: emblem, name, health, status and the cards it has planned.

const ICON_UNKNOWN: Texture2D = preload("res://art/ui/icons/ui_unknown.svg")

var combatant: Node3D
var ai: EnemyAIController3D
var style_set: CardStyleSet = preload("res://resources/ui/cards/card_style_set.tres")
var _health_tween: Tween

@onready var emblem: TextureRect = %Emblem
@onready var name_label: Label = %NameLabel
@onready var health_bar: ProgressBar = %HealthBar
@onready var health_label: Label = %HealthLabel
@onready var status_row: UnitStatusRow = %StatusRow
@onready var intent_row: HBoxContainer = %IntentRow


func bind(enemy: Node3D, controller: EnemyAIController3D) -> void:
	combatant = enemy
	ai = controller
	name_label.text = str(combatant.get("combatant_label"))
	var portrait := combatant.get("portrait") as Texture2D
	if portrait != null:
		emblem.texture = portrait
	status_row.bind_combatant(combatant)
	var parent := combatant.get_parent()
	var ability_system := parent.get_node_or_null("AbilitySystem") if parent != null else null
	if ability_system != null:
		# 悬停显示职业 / 敌人的被动与资源规则。
		tooltip_text = str(ability_system.call("get_rules_text", combatant))
	var fill := health_bar.get_theme_stylebox(&"fill").duplicate() as StyleBoxFlat
	fill.bg_color = UIPalette.HEALTH_ENEMY
	health_bar.add_theme_stylebox_override(&"fill", fill)
	combatant.connect("health_changed", _on_health_changed)
	health_bar.max_value = maxf(float(combatant.get("max_health")), 1.0)
	health_bar.value = float(combatant.call("get_current_hp"))
	_on_health_changed(int(combatant.call("get_current_hp")), int(combatant.get("max_health")))
	if ai != null:
		ai.plans_changed.connect(refresh_intent)
	refresh_intent()


func refresh_intent() -> void:
	for child in intent_row.get_children():
		child.queue_free()
	var commands: Array[CardCommand] = []
	if ai != null and CombatantStatus.is_alive(combatant):
		var plan := ai.get_beat_plan(0)
		if plan != null:
			commands = plan.get_commands()
	if commands.is_empty():
		intent_row.add_child(_make_intent_icon(ICON_UNKNOWN, Color(UIPalette.PARCHMENT, 0.45), "意图未明：敌人将在结算开始时决定行动。"))
		return
	for command in commands:
		if command == null or command.card_data == null:
			continue
		var style := style_set.get_style(command.card_data)
		var icon := command.card_data.icon if command.card_data.icon != null else style.default_icon
		intent_row.add_child(_make_intent_icon(icon, style.accent.lightened(0.35), "%s：%s" % [command.card_data.display_name, command.card_data.description]))


func _make_intent_icon(texture: Texture2D, tint: Color, tip: String) -> Control:
	var holder := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.5)
	box.border_color = Color(tint, 0.7)
	box.set_border_width_all(1)
	box.set_corner_radius_all(5)
	box.set_content_margin_all(3)
	holder.add_theme_stylebox_override(&"panel", box)
	holder.tooltip_text = tip
	var icon := TextureRect.new()
	icon.texture = texture
	icon.custom_minimum_size = Vector2(24, 24)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.modulate = tint
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(icon)
	return holder


func _on_health_changed(current: int, maximum: int) -> void:
	health_bar.max_value = maxf(float(maximum), 1.0)
	if _health_tween != null and _health_tween.is_valid():
		_health_tween.kill()
	_health_tween = create_tween()
	_health_tween.tween_property(health_bar, "value", clampf(float(current), 0.0, health_bar.max_value), 0.3)
	health_label.text = "%d / %d" % [maxi(current, 0), maximum] if current > 0 else "已击败"
	modulate = Color.WHITE if current > 0 else Color(0.5, 0.5, 0.5, 0.7)
	if current <= 0:
		refresh_intent()

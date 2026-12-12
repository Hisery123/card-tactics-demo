class_name CardView
extends Button
## Reusable card face. Everything shown is derived from a CardData resource and
## the shared CardStyleSet, so new cards need no UI work.

signal card_selected(card: CardData)

const COMPACT_HEIGHT := 150.0

@export var card_data: CardData
@export var style_set: CardStyleSet = preload("res://resources/ui/cards/card_style_set.tres")
## How far the card lifts when hovered or selected (hand cards rest partly
## below the screen edge so they do not cover the battlefield).
@export var hover_raise: float = 128.0
@export var selected_raise: float = 46.0
@export var hover_scale: float = 1.06
@export var selected_scale: float = 1.0
@export var animation_time: float = 0.14

@onready var frame: Panel = %Frame
@onready var header: PanelContainer = %Header
@onready var timing_badge: Label = %TimingBadge
@onready var name_label: Label = %NameLabel
@onready var art_background: TextureRect = %ArtBackground
@onready var icon_glow: TextureRect = %IconGlow
@onready var icon_rect: TextureRect = %IconRect
@onready var aim_preview: CardAimPreview = %AimPreview
@onready var category_label: Label = %CategoryLabel
@onready var description_label: Label = %DescriptionLabel
@onready var stats_row: HFlowContainer = %StatsRow
@onready var selection_glow: Panel = %SelectionGlow
@onready var disabled_veil: Panel = %DisabledVeil

var is_selected: bool = false
var is_hovered: bool = false
var is_committed: bool = false
var normal_position: Vector2 = Vector2.ZERO
var pose_initialized: bool = false
var selection_tween: Tween
var _frame_style: StyleBoxFlat
var _header_style: StyleBoxFlat
var _note_label: Label
## Resting scale in a crowded hand; hovering restores the full size.
var base_scale: float = 1.0


func _ready() -> void:
	text = ""
	set_children_mouse_filter_ignore(self)
	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)
	mouse_entered.connect(_on_hover_changed.bind(true))
	mouse_exited.connect(_on_hover_changed.bind(false))
	_frame_style = (frame.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	frame.add_theme_stylebox_override(&"panel", _frame_style)
	_header_style = (header.get_theme_stylebox(&"panel") as StyleBoxFlat).duplicate()
	header.add_theme_stylebox_override(&"panel", _header_style)
	aim_preview.visible = false
	selection_glow.visible = false
	call_deferred("_initialize_pose")
	refresh_card()


func _initialize_pose() -> void:
	if is_committed:
		# Action slots lay the card out from its top-left corner.
		pivot_offset = Vector2.ZERO
		return
	pivot_offset = size * 0.5
	if not pose_initialized:
		normal_position = position
		pose_initialized = true


func configure_hand_pose(base_position: Vector2) -> void:
	position = base_position
	normal_position = base_position
	pivot_offset = size * 0.5
	pose_initialized = true
	scale = Vector2.ONE * base_scale
	z_index = 0
	is_selected = false
	is_hovered = false
	selection_glow.visible = false
	aim_preview.visible = false
	aim_preview.clear_aim_state()


func setup(new_card_data: CardData) -> void:
	card_data = new_card_data
	if is_node_ready():
		refresh_card()


func refresh_card() -> void:
	for chip in stats_row.get_children():
		chip.queue_free()
	if card_data == null:
		name_label.text = "未设置卡牌"
		category_label.text = ""
		description_label.text = ""
		timing_badge.text = ""
		icon_rect.texture = null
		icon_glow.texture = null
		disabled = true
		return
	disabled = false
	var style := style_set.get_style(card_data)
	name_label.text = card_data.display_name
	timing_badge.text = CardStyleSet.get_timing_glyph(card_data)
	category_label.text = "%s · %s" % [style.display_name, CardStyleSet.get_timing_name(card_data)]
	category_label.add_theme_color_override(&"font_color", style.accent.lightened(0.45))
	description_label.text = card_data.description
	tooltip_text = ""
	var icon := card_data.icon if card_data.icon != null else style.default_icon
	icon_rect.texture = icon
	icon_glow.texture = icon
	icon_glow.modulate = Color(style.accent.lightened(0.3), 0.35)
	art_background.texture = style.get_art_texture()
	_frame_style.border_color = style.accent.lerp(UIPalette.GOLD, 0.45)
	_header_style.bg_color = style.accent.darkened(0.45)
	_header_style.border_color = style.accent.lightened(0.1)
	for entry in build_stat_entries():
		stats_row.add_child(_make_chip(str(entry["text"]), entry["color"] as Color))


## Small badge over the art: cooldown ("休 1") or a class note ("竖劈").
func set_note(note: String, blocked: bool = false) -> void:
	if _note_label == null:
		if note.is_empty():
			return
		_note_label = _make_chip("", UIPalette.GOLD_BRIGHT)
		_note_label.add_theme_font_size_override(&"font_size", 15)
		add_child(_note_label)
		_note_label.position = Vector2(8.0, 44.0)
	_note_label.text = note
	_note_label.visible = not note.is_empty()
	_note_label.add_theme_color_override(&"font_color", UIPalette.DANGER if blocked else UIPalette.GOLD_BRIGHT)
	icon_rect.modulate = Color(0.45, 0.45, 0.5) if blocked else Color.WHITE


func _on_pressed() -> void:
	if card_data == null:
		return
	card_selected.emit(card_data)


func _on_hover_changed(hovered: bool) -> void:
	is_hovered = hovered and not disabled and not is_committed
	_animate_pose(false)


func set_selected(selected: bool, instant: bool = false) -> void:
	if is_selected == selected and not instant:
		return
	is_selected = selected
	if not pose_initialized:
		normal_position = position
		pose_initialized = true
	if selected:
		# 选中时，插图区域切换成战术仪表盘。
		aim_preview.visible = true
		icon_rect.modulate = Color(0.45, 0.45, 0.45, 1.0)
	else:
		aim_preview.visible = false
		aim_preview.clear_aim_state()
		icon_rect.modulate = Color.WHITE
	_animate_pose(instant)


func _animate_pose(instant: bool) -> void:
	if is_committed or not pose_initialized:
		return
	if selection_tween != null and selection_tween.is_valid():
		selection_tween.kill()
	var target_position := normal_position
	var target_scale := Vector2.ONE * base_scale
	if is_hovered:
		target_position.y -= hover_raise
		target_scale = Vector2.ONE * maxf(hover_scale, base_scale)
		z_index = 20
	elif is_selected:
		target_position.y -= selected_raise
		target_scale = Vector2.ONE * selected_scale * base_scale
		z_index = 10
	else:
		z_index = 0
	selection_glow.visible = is_selected or is_hovered
	selection_glow.modulate = Color.WHITE if is_selected else Color(1, 1, 1, 0.55)
	if instant:
		position = target_position
		scale = target_scale
		return
	selection_tween = create_tween()
	selection_tween.set_parallel(true)
	selection_tween.set_trans(Tween.TRANS_BACK if is_selected else Tween.TRANS_QUAD)
	selection_tween.set_ease(Tween.EASE_OUT)
	selection_tween.tween_property(self, "position", target_position, animation_time)
	selection_tween.tween_property(self, "scale", target_scale, animation_time)


func _draw() -> void:
	# Button redraws whenever `disabled` changes; keep the veil in step.
	if disabled_veil != null:
		disabled_veil.visible = disabled and not is_committed
		if disabled and is_hovered:
			is_hovered = false
			_animate_pose(false)


func update_aim_preview(state: Dictionary) -> void:
	if not is_selected:
		return
	aim_preview.visible = true
	aim_preview.set_aim_state(state)


func clear_aim_preview() -> void:
	aim_preview.clear_aim_state()


# ---------- 盖牌槽中的冻结卡面 ----------

func configure_committed_preview(frozen_aim_state: Dictionary) -> void:
	if selection_tween != null and selection_tween.is_valid():
		selection_tween.kill()
	is_selected = false
	is_hovered = false
	is_committed = true
	disabled = true
	# 让鼠标事件穿透到ActionSlot本身，这样左键/右键操作的是整个盖牌槽。
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Compact face: name + art only, so it stays readable when scaled down.
	category_label.visible = false
	description_label.visible = false
	stats_row.visible = false
	selection_glow.visible = false
	disabled_veil.visible = false
	custom_minimum_size.y = COMPACT_HEIGHT
	size = Vector2(size.x, COMPACT_HEIGHT)
	pivot_offset = Vector2.ZERO
	position = Vector2.ZERO
	scale = Vector2.ONE
	z_index = 0
	if bool(frozen_aim_state.get("active", false)):
		aim_preview.visible = true
		aim_preview.set_aim_state(frozen_aim_state)
		icon_rect.modulate = Color(0.42, 0.42, 0.42, 1.0)
	else:
		aim_preview.visible = false
		aim_preview.clear_aim_state()
		icon_rect.modulate = Color.WHITE


func get_is_selected() -> bool:
	return is_selected


func get_category_text(category_value: int) -> String:
	match category_value:
		CardData.CardCategory.MOVEMENT:
			return "移动牌"
		CardData.CardCategory.ATTACK:
			return "攻击牌"
		CardData.CardCategory.SKILL:
			return "技能牌"
		CardData.CardCategory.DEFENSE:
			return "防御牌"
		CardData.CardCategory.UTILITY:
			return "功能牌"
	return "未分类"


## Stat chips derived from the card's data fields.
func build_stat_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if card_data.damage > 0:
		var hits := " ×%d" % card_data.projectile_count if card_data.projectile_count > 1 else ""
		entries.append({"text": "伤害 %d%s" % [card_data.damage, hits], "color": UIPalette.DAMAGE})
	if card_data.healing > 0:
		entries.append({"text": "治疗 %d" % card_data.healing, "color": UIPalette.HEAL})
	if card_data.shield > 0:
		entries.append({"text": "护盾 %d" % card_data.shield, "color": Color("9fc4ff")})
	if card_data.move_distance > 0.0:
		entries.append({"text": "移动 %.0f" % card_data.move_distance, "color": Color("8fe0a0")})
	if card_data.range_distance > 0.0:
		entries.append({"text": "射程 %.0f" % card_data.range_distance, "color": UIPalette.PARCHMENT})
	if card_data.slow_move_multiplier < 0.999:
		entries.append({"text": "减速 %d%%" % roundi((1.0 - card_data.slow_move_multiplier) * 100.0), "color": UIPalette.STATUS})
	if card_data.control_effect == CardData.ControlEffect.SKIP_NEXT_COMMAND:
		entries.append({"text": "束缚", "color": UIPalette.STATUS})
	return entries


func build_stats_text() -> String:
	var parts := PackedStringArray()
	for entry in build_stat_entries():
		parts.append(str(entry["text"]))
	return "无数值" if parts.is_empty() else "｜".join(parts)


func _make_chip(chip_text: String, color: Color) -> Label:
	var chip := Label.new()
	chip.text = chip_text
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_theme_font_size_override(&"font_size", 12)
	chip.add_theme_color_override(&"font_color", color)
	chip.add_theme_constant_override(&"shadow_offset_y", 1)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.45)
	box.border_color = Color(color, 0.45)
	box.set_border_width_all(1)
	box.set_corner_radius_all(8)
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 0
	box.content_margin_bottom = 1
	chip.add_theme_stylebox_override(&"normal", box)
	return chip


func set_children_mouse_filter_ignore(parent_node: Node) -> void:
	for child in parent_node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_children_mouse_filter_ignore(child)

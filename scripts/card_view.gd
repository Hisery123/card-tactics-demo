class_name CardView
extends Button


signal card_selected(card: CardData)


@export var card_data: CardData


@onready var name_label: Label = (
	$MarginContainer/VBoxContainer/NameLabel
)

@onready var category_label: Label = (
	$MarginContainer/VBoxContainer/CategoryLabel
)

@onready var icon_rect: TextureRect = (
	$MarginContainer/VBoxContainer/IconRect
)

@onready var aim_preview: CardAimPreview = (
	$MarginContainer/VBoxContainer/IconRect/AimPreview
)

@onready var description_label: Label = (
	$MarginContainer/VBoxContainer/DescriptionLabel
)

@onready var stats_label: Label = (
	$MarginContainer/VBoxContainer/StatsLabel
)


@export var selected_raise: float = 22.0
@export var selected_scale: float = 1.06
@export var animation_time: float = 0.13


var is_selected: bool = false
var normal_position: Vector2 = Vector2.ZERO
var pose_initialized: bool = false
var selection_tween: Tween


func _ready() -> void:
	text = ""

	set_children_mouse_filter_ignore(self)

	if not pressed.is_connected(_on_pressed):
		pressed.connect(_on_pressed)

	aim_preview.visible = false

	call_deferred("_initialize_pose")

	refresh_card()


func _initialize_pose() -> void:
	pivot_offset = size * 0.5

	if not pose_initialized:
		normal_position = position
		pose_initialized = true


func configure_hand_pose(base_position: Vector2) -> void:
	position = base_position
	normal_position = base_position
	pivot_offset = size * 0.5
	pose_initialized = true

	scale = Vector2.ONE
	z_index = 0
	is_selected = false

	aim_preview.visible = false
	aim_preview.clear_aim_state()


func setup(new_card_data: CardData) -> void:
	card_data = new_card_data

	if is_node_ready():
		refresh_card()


func refresh_card() -> void:
	if card_data == null:
		name_label.text = "未设置卡牌"
		category_label.text = "无分类"
		description_label.text = "请为CardView指定CardData。"
		stats_label.text = "无数值"
		icon_rect.texture = null
		disabled = true
		return

	disabled = false

	name_label.text = card_data.display_name
	category_label.text = get_category_text(
		card_data.category
	)

	description_label.text = card_data.description
	icon_rect.texture = card_data.icon
	stats_label.text = build_stats_text()
	tooltip_text = card_data.description


func _on_pressed() -> void:
	if card_data == null:
		return

	card_selected.emit(card_data)


func set_selected(
	selected: bool,
	instant: bool = false
) -> void:
	if is_selected == selected and not instant:
		return

	is_selected = selected

	if not pose_initialized:
		normal_position = position
		pose_initialized = true

	if (
		selection_tween != null
		and selection_tween.is_valid()
	):
		selection_tween.kill()

	var target_position: Vector2 = normal_position
	var target_scale: Vector2 = Vector2.ONE

	if selected:
		target_position.y -= selected_raise
		target_scale = Vector2.ONE * selected_scale
		z_index = 20

		# 选中时，插图区域切换成战术仪表盘。
		aim_preview.visible = true
		icon_rect.modulate = Color(0.45, 0.45, 0.45, 1.0)
	else:
		z_index = 0
		aim_preview.visible = false
		aim_preview.clear_aim_state()
		icon_rect.modulate = Color.WHITE

	if instant:
		position = target_position
		scale = target_scale
		return

	selection_tween = create_tween()
	selection_tween.set_parallel(true)
	selection_tween.set_trans(Tween.TRANS_QUAD)
	selection_tween.set_ease(Tween.EASE_OUT)

	selection_tween.tween_property(
		self,
		"position",
		target_position,
		animation_time
	)

	selection_tween.tween_property(
		self,
		"scale",
		target_scale,
		animation_time
	)


func update_aim_preview(state: Dictionary) -> void:
	if not is_selected:
		return

	aim_preview.visible = true
	aim_preview.set_aim_state(state)


func clear_aim_preview() -> void:
	aim_preview.clear_aim_state()


# ---------- 盖牌槽中的冻结卡面 ----------

func configure_committed_preview(
	frozen_aim_state: Dictionary
) -> void:
	if (
		selection_tween != null
		and selection_tween.is_valid()
	):
		selection_tween.kill()

	is_selected = false
	disabled = true

	# 让鼠标事件穿透到ActionSlot本身，
	# 这样左键/右键操作的是整个盖牌槽。
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	position = Vector2.ZERO
	scale = Vector2.ONE
	z_index = 0

	if bool(frozen_aim_state.get("active", false)):
		aim_preview.visible = true
		aim_preview.set_aim_state(
			frozen_aim_state
		)

		# 让仪表盘比原卡图更醒目。
		icon_rect.modulate = Color(
			0.42,
			0.42,
			0.42,
			1.0
		)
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


func build_stats_text() -> String:
	var parts := PackedStringArray()

	if card_data.damage > 0:
		parts.append("伤害 %d" % card_data.damage)

	if card_data.healing > 0:
		parts.append("治疗 %d" % card_data.healing)

	if card_data.shield > 0:
		parts.append("护盾 %d" % card_data.shield)

	if card_data.move_distance > 0.0:
		parts.append("移动 %.0f" % card_data.move_distance)

	if card_data.range_distance > 0.0:
		parts.append("范围 %.0f" % card_data.range_distance)

	if parts.is_empty():
		return "无数值"

	return "｜".join(parts)


func set_children_mouse_filter_ignore(parent_node: Node) -> void:
	for child in parent_node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE

		set_children_mouse_filter_ignore(child)

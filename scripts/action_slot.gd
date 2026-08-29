class_name ActionSlot
extends Control


signal right_clicked(slot: ActionSlot)


@export var slot_minimum_size: Vector2 = Vector2(150.0, 165.0)
@export var committed_card_scale: float = 0.58
@export var stack_offset: Vector2 = Vector2(7.0, -4.0)
@export var order_cells_enabled: bool = false


var title_text: String = "行动拍"
var entries: Array[Dictionary] = []
var interaction_enabled: bool = true

var title_label: Label
var hint_label: Label
var card_layer: Control
var order_labels: Array[Label] = []


func _ready() -> void:
	custom_minimum_size = slot_minimum_size
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false

	_build_internal_ui()
	update_hint_text()
	queue_redraw()


func _build_internal_ui() -> void:
	if title_label != null:
		return

	title_label = Label.new()
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.position = Vector2(6.0, 3.0)
	title_label.size = Vector2(slot_minimum_size.x - 12.0, 22.0)
	add_child(title_label)

	hint_label = Label.new()
	hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.position = Vector2(4.0, slot_minimum_size.y - 22.0)
	hint_label.size = Vector2(slot_minimum_size.x - 8.0, 18.0)
	hint_label.modulate = Color(0.75, 0.75, 0.75, 0.85)
	add_child(hint_label)
	if order_cells_enabled:
		_build_order_labels()

	card_layer = Control.new()
	card_layer.name = "CardLayer"
	card_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_layer.clip_contents = false
	card_layer.position = Vector2(8.0, 26.0)
	card_layer.size = Vector2(
		slot_minimum_size.x - 16.0,
		slot_minimum_size.y - 50.0
	)
	add_child(card_layer)

	set_title(title_text)


func _build_order_labels() -> void:
	var cell_width := slot_minimum_size.x * 0.5
	for index in range(2):
		var label := Label.new()
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector2(cell_width * index, 27.0)
		label.size = Vector2(cell_width, slot_minimum_size.y - 27.0)
		label.text = "第一顺序" if index == 0 else "第二顺序"
		label.modulate = Color(0.66, 0.72, 0.82, 0.55)
		add_child(label)
		order_labels.append(label)


func set_title(new_title: String) -> void:
	title_text = new_title

	if title_label != null:
		title_label.text = new_title


func set_interaction_enabled(enabled: bool) -> void:
	interaction_enabled = enabled
	update_hint_text()
	queue_redraw()


func add_committed_command(
	card_scene: PackedScene,
	command: CardCommand
) -> void:
	if card_scene == null or command == null:
		return

	if command.card_data == null:
		return

	var card_view = card_scene.instantiate()

	if not card_view is CardView:
		push_error("行动槽要求Card Scene根节点使用CardView脚本。")
		card_view.queue_free()
		return

	card_layer.add_child(card_view)

	card_view.setup(command.card_data)
	card_view.configure_committed_preview(
		command.frozen_aim_state
	)

	var entry := {
		"command": command,
		"view": card_view
	}

	entries.append(entry)
	_layout_cards()
	update_hint_text()
	queue_redraw()


func _layout_cards() -> void:
	for index in range(entries.size()):
		var entry: Dictionary = entries[index]
		var card_view = entry.get("view", null)

		if not is_instance_valid(card_view):
			continue

		card_view.scale = Vector2.ONE * committed_card_scale

		var scaled_size: Vector2 = (
			card_view.size * committed_card_scale
		)

		if order_cells_enabled:
			var cell_width := card_layer.size.x * 0.5
			card_view.position = Vector2(
				cell_width * index + (cell_width - scaled_size.x) * 0.5,
				maxf(0.0, (card_layer.size.y - scaled_size.y) * 0.5)
			)
		else:
			var base_position := Vector2(
				(card_layer.size.x - scaled_size.x) * 0.5,
				maxf(0.0, (card_layer.size.y - scaled_size.y) * 0.5)
			)
			card_view.position = (
				base_position
				+ stack_offset * float(index)
			)

		card_view.z_index = index + 1

	for index in range(order_labels.size()):
		order_labels[index].visible = index >= entries.size()


func pop_top_card(
	animate: bool = true
) -> Dictionary:
	if entries.is_empty():
		return {}

	var entry: Dictionary = entries.pop_back()
	var card_view = entry.get("view", null)

	if is_instance_valid(card_view):
		if animate:
			var tween := create_tween()
			tween.set_parallel(true)
			tween.set_trans(Tween.TRANS_QUAD)
			tween.set_ease(Tween.EASE_OUT)

			tween.tween_property(
				card_view,
				"position",
				card_view.position + Vector2(0.0, -65.0),
				0.18
			)

			tween.tween_property(
				card_view,
				"modulate:a",
				0.0,
				0.18
			)

			tween.finished.connect(
				card_view.queue_free
			)
		else:
			card_view.queue_free()

	_layout_cards()
	update_hint_text()
	queue_redraw()

	return entry


func clear_cards(animate: bool = false) -> void:
	while not entries.is_empty():
		pop_top_card(animate)

	update_hint_text()


func get_card_count() -> int:
	return entries.size()


func update_hint_text() -> void:
	if hint_label == null:
		return

	if not interaction_enabled:
		hint_label.text = ""
	elif order_cells_enabled:
		hint_label.text = ""
	elif entries.size() > 0:
		hint_label.text = "右键弹出"
	else:
		hint_label.text = ""


func _gui_input(event: InputEvent) -> void:
	if not interaction_enabled:
		return

	if not event is InputEventMouseButton:
		return

	if not event.pressed:
		return

	if event.button_index == MOUSE_BUTTON_RIGHT:
		if entries.size() > 0:
			right_clicked.emit(self)
			accept_event()


func _draw() -> void:
	var border_color := Color(0.55, 0.70, 0.90, 0.90)

	if not interaction_enabled:
		border_color = Color(0.40, 0.40, 0.40, 0.60)

	draw_rect(
		Rect2(Vector2.ZERO, size),
		Color(0.07, 0.08, 0.11, 0.88),
		true
	)

	draw_rect(
		Rect2(Vector2.ZERO, size),
		border_color,
		false,
		2.0
	)

	if order_cells_enabled:
		draw_line(
			Vector2(0.0, 27.0),
			Vector2(size.x, 27.0),
			border_color.darkened(0.25),
			1.0
		)
		draw_line(
			Vector2(size.x * 0.5, 27.0),
			Vector2(size.x * 0.5, size.y),
			border_color.darkened(0.25),
			1.0
		)

class_name HandManager
extends HBoxContainer


@export var card_scene: PackedScene
@export var starting_cards: Array[CardData]


signal card_selected(card_data: CardData)


@export var card_slot_size: Vector2 = Vector2(180.0, 240.0)
@export var card_base_offset: Vector2 = Vector2(5.0, 10.0)
@export var card_display_scale: float = 1.0


var card_views: Array[CardView] = []
var selected_card_view: CardView = null


func _ready() -> void:
	build_starting_hand()


func build_starting_hand() -> void:
	selected_card_view = null
	card_views.clear()

	for child in get_children():
		child.queue_free()

	for card_data in starting_cards:
		add_card(card_data)


func set_starting_cards(cards: Array[CardData]) -> void:
	starting_cards = cards.duplicate()
	build_starting_hand()


func add_card(card_data: CardData) -> void:
	if card_data == null:
		return

	if card_scene == null:
		push_error("HandManager没有设置Card Scene。")
		return

	var card_slot := Control.new()
	card_slot.name = "CardSlot"
	card_slot.custom_minimum_size = card_slot_size
	card_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card_slot.clip_contents = false

	add_child(card_slot)

	var new_card = card_scene.instantiate()

	if not new_card is CardView:
		push_error("Card Scene根节点必须使用CardView脚本。")
		card_slot.queue_free()
		return

	card_slot.add_child(new_card)

	if new_card.size.x <= 1.0 or new_card.size.y <= 1.0:
		new_card.size = Vector2(170.0, 230.0)

	new_card.position = card_base_offset
	new_card.scale = Vector2.ONE * card_display_scale
	new_card.setup(card_data)
	new_card.configure_hand_pose(card_base_offset)

	card_views.append(new_card)

	new_card.card_selected.connect(
		_on_card_view_clicked.bind(new_card)
	)


func _on_card_view_clicked(
	card_data: CardData,
	card_view: CardView
) -> void:
	if card_view == null:
		return

	if selected_card_view == card_view:
		card_view.set_selected(false)
		selected_card_view = null
		card_selected.emit(card_data)
		return

	if selected_card_view != null:
		if is_instance_valid(selected_card_view):
			selected_card_view.set_selected(false)

	selected_card_view = card_view
	selected_card_view.set_selected(true)

	card_selected.emit(card_data)


func clear_selection() -> void:
	if selected_card_view == null:
		return

	if is_instance_valid(selected_card_view):
		selected_card_view.set_selected(false)

	selected_card_view = null


func update_selected_aim_preview(state: Dictionary) -> void:
	if selected_card_view == null:
		return

	if not is_instance_valid(selected_card_view):
		return

	selected_card_view.update_aim_preview(state)


func clear_selected_aim_preview() -> void:
	if selected_card_view == null:
		return

	if not is_instance_valid(selected_card_view):
		return

	selected_card_view.clear_aim_preview()


func get_selected_card_data() -> CardData:
	if selected_card_view == null:
		return null

	if not is_instance_valid(selected_card_view):
		return null

	return selected_card_view.card_data


func set_cards_enabled(enabled: bool) -> void:
	for card_view in card_views:
		if is_instance_valid(card_view):
			card_view.disabled = not enabled


func set_card_enabled(card_data: CardData, enabled: bool) -> void:
	for card_view in card_views:
		if is_instance_valid(card_view) and card_view.card_data == card_data:
			card_view.disabled = not enabled


func set_card_note(card_data: CardData, note: String, blocked: bool = false) -> void:
	for card_view in card_views:
		if is_instance_valid(card_view) and card_view.card_data == card_data:
			card_view.set_note(note, blocked)

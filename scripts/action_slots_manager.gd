class_name ActionSlotsManager
extends HBoxContainer


signal pop_requested(slot_index: int)

# 预留给未来瞬发/速攻牌系统。
# 现在只有普通牌，所以这个信号不会被触发。
signal internal_order_changed(slot_index: int)


@export var card_scene: PackedScene = preload(
	"res://scenes/ui/card_view.tscn"
)

@export var slot_count: int = 2
@export var slot_separation: int = 14


var slots: Array[ActionSlot] = []


func _ready() -> void:
	add_theme_constant_override(
		"separation",
		slot_separation
	)

	custom_minimum_size = Vector2(320.0, 165.0)

	if get_child_count() == 0:
		_build_slots()
	else:
		_collect_existing_slots()

	refresh_slot_titles()


func _build_slots() -> void:
	for _index in range(slot_count):
		var slot := ActionSlot.new()
		add_child(slot)
		_register_slot(slot)


func _collect_existing_slots() -> void:
	slots.clear()

	for child in get_children():
		if child is ActionSlot:
			_register_slot(child)


func _register_slot(slot: ActionSlot) -> void:
	if slots.has(slot):
		return

	slots.append(slot)

	slot.right_clicked.connect(
		_on_slot_right_clicked
	)

	slot.internal_order_changed.connect(
		_on_slot_internal_order_changed
	)


func refresh_slot_titles() -> void:
	for index in range(get_child_count()):
		var slot = get_child(index)

		if slot is ActionSlot:
			slot.set_title(
				"行动拍 %d" % (index + 1)
			)


func commit_command(
	slot_index: int,
	command: CardCommand
) -> void:
	var slot := get_slot_at(slot_index)

	if slot == null:
		return

	slot.add_committed_command(
		card_scene,
		command
	)


func apply_card_pop(
	slot_index: int,
	animate: bool = true
) -> void:
	var slot := get_slot_at(slot_index)

	if slot == null:
		return

	slot.pop_top_card(animate)


func clear_all(
	animate: bool = false
) -> void:
	for child in get_children():
		if child is ActionSlot:
			child.clear_cards(animate)


func set_interaction_enabled(
	enabled: bool
) -> void:
	for child in get_children():
		if child is ActionSlot:
			child.set_interaction_enabled(
				enabled
			)


func get_slot_at(
	slot_index: int
) -> ActionSlot:
	if (
		slot_index < 0
		or slot_index >= get_child_count()
	):
		return null

	var node = get_child(slot_index)

	if node is ActionSlot:
		return node

	return null


func _on_slot_right_clicked(
	slot: ActionSlot
) -> void:
	var slot_index: int = slot.get_index()

	if slot.get_card_count() <= 0:
		return

	pop_requested.emit(slot_index)


func _on_slot_internal_order_changed(
	slot: ActionSlot
) -> void:
	internal_order_changed.emit(
		slot.get_index()
	)

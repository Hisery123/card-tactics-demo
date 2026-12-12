class_name ForestTrialMenu
extends Control
## Class select and encounter select for the forest trial.
## Picks one or two heroes (any class, duplicates allowed) and an enemy
## line-up, stores the choice in ForestTrialConfig and starts the battle.

const BATTLE_SCENE := "res://scenes/combat/forest_trial_battle.tscn"
const MAIN_MENU_SCENE := "res://scenes/ui/menu/main_menu.tscn"

@export var catalog: CombatCatalog = preload("res://resources/combat/forest_catalog.tres")

var _party_size: int = 1
var _hero_ids: Array[StringName] = [&"weaver", &"tide"]
var _encounter_id: StringName = &"solo_wolf"
var _class_buttons: Array = [[], []]
var _encounter_buttons: Dictionary = {}
var _size_buttons: Array[Button] = []
var _slot_boxes: Array[Control] = []
var _detail: VBoxContainer
var _detail_title: Label
var _start_button: Button


func _ready() -> void:
	_party_size = clampi(ForestTrialConfig.hero_ids.size(), 1, 2)
	for index in range(ForestTrialConfig.hero_ids.size()):
		_hero_ids[index] = ForestTrialConfig.hero_ids[index]
	_encounter_id = ForestTrialConfig.encounter_id
	_build()
	_refresh()
	_show_unit(catalog.find_unit(_hero_ids[0]))
	_start_button.grab_focus()
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.call("play_ambience", &"")
		audio.call("play_music", &"music_menu", 1.5)


# ---------- Layout ----------

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.06, 0.075, 0.07)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36 if side in ["left", "right"] else 22)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 12)
	margin.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := _label("森林试炼", &"TitleLabel")
	title.add_theme_font_size_override(&"font_size", 52)
	header.add_child(title)
	var subtitle := _label("　选择职业与遭遇，直接进入战斗测试　·　数值版本 %s" % catalog.version, &"HintLabel")
	subtitle.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(subtitle)
	root.add_child(HSeparator.new())

	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override(&"separation", 18)
	root.add_child(columns)
	columns.add_child(_build_party_column())
	columns.add_child(_build_detail_column())
	columns.add_child(_build_encounter_column())

	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	footer.add_theme_constant_override(&"separation", 14)
	root.add_child(footer)
	var hint := _label("战斗中：左键选牌，右键确认目标，右键行动槽撤回；顶部可随时重新开始或更换阵容。", &"HintLabel")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	var back := Button.new()
	back.text = "返回主菜单"
	back.custom_minimum_size = Vector2(190, 52)
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file(MAIN_MENU_SCENE))
	footer.add_child(back)
	_start_button = Button.new()
	_start_button.name = "StartButton"
	_start_button.text = "开始战斗"
	_start_button.theme_type_variation = &"PrimaryButton"
	_start_button.custom_minimum_size = Vector2(240, 52)
	_start_button.pressed.connect(start_battle)
	footer.add_child(_start_button)


func _build_party_column() -> Control:
	var column := _panel_column("队伍", 470)
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override(&"separation", 8)
	column.add_child(sizes)
	for count in [1, 2]:
		var button := _toggle("单人" if count == 1 else "双人", 216)
		button.pressed.connect(_set_party_size.bind(count))
		sizes.add_child(button)
		_size_buttons.append(button)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override(&"separation", 8)
	column.add_child(slots)
	for slot in range(2):
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 5)
		slots.add_child(box)
		_slot_boxes.append(box)
		box.add_child(_label("英雄 %s" % ("一" if slot == 0 else "二"), &"HeaderLabel"))
		for definition in catalog.classes:
			var button := _toggle(definition.display_name, 216)
			button.icon = _swatch(definition.tint)
			button.pressed.connect(_set_hero.bind(slot, definition.unit_id))
			button.mouse_entered.connect(_show_unit.bind(definition))
			box.add_child(button)
			(_class_buttons[slot] as Array).append([definition.unit_id, button])
	return column.get_parent().get_parent()


func _build_detail_column() -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"HudPlate"
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	panel.add_child(box)
	_detail_title = _label("", &"HeaderLabel")
	box.add_child(_detail_title)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_detail = VBoxContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.add_theme_constant_override(&"separation", 7)
	scroll.add_child(_detail)
	return panel


func _build_encounter_column() -> Control:
	var column := _panel_column("遭遇", 300)
	for encounter in catalog.encounters:
		var button := _toggle(encounter.display_name, 270)
		button.tooltip_text = encounter.summary
		button.pressed.connect(_set_encounter.bind(encounter.encounter_id))
		button.mouse_entered.connect(_show_encounter.bind(encounter))
		column.add_child(button)
		_encounter_buttons[encounter.encounter_id] = button
	return column.get_parent().get_parent()


## Returns the VBox inside a titled, scrollable panel of fixed width.
func _panel_column(title: String, width: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"HudPlate"
	panel.custom_minimum_size.x = width
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 5)
	scroll.add_child(box)
	box.add_child(_label(title, &"HeaderLabel"))
	return box


func _label(text: String, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	if not variation.is_empty():
		label.theme_type_variation = variation
	return label


func _toggle(text: String, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(width, 34)
	return button


func _swatch(color: Color) -> Texture2D:
	var image := Image.create(14, 14, false, Image.FORMAT_RGBA8)
	image.fill(color)
	return ImageTexture.create_from_image(image)


# ---------- State ----------

func _set_party_size(count: int) -> void:
	_party_size = count
	_refresh()


func _set_hero(slot: int, unit_id: StringName) -> void:
	_hero_ids[slot] = unit_id
	_refresh()
	_show_unit(catalog.find_unit(unit_id))


func _set_encounter(encounter_id: StringName) -> void:
	_encounter_id = encounter_id
	_refresh()
	_show_encounter(catalog.find_encounter(encounter_id))


func _refresh() -> void:
	for index in range(_size_buttons.size()):
		_size_buttons[index].set_pressed_no_signal(_party_size == index + 1)
	for slot in range(2):
		_slot_boxes[slot].modulate.a = 1.0 if slot < _party_size else 0.35
		for entry: Array in _class_buttons[slot]:
			var button: Button = entry[1]
			button.set_pressed_no_signal(entry[0] == _hero_ids[slot])
			button.disabled = slot >= _party_size
	for encounter_id: StringName in _encounter_buttons:
		(_encounter_buttons[encounter_id] as Button).set_pressed_no_signal(encounter_id == _encounter_id)


func start_battle() -> void:
	var chosen: Array[StringName] = []
	for slot in range(_party_size):
		chosen.append(_hero_ids[slot])
	ForestTrialConfig.hero_ids = chosen
	ForestTrialConfig.encounter_id = _encounter_id
	get_tree().change_scene_to_file(BATTLE_SCENE)


# ---------- Details ----------

func _clear_detail() -> void:
	for child in _detail.get_children():
		child.queue_free()


func _show_encounter(encounter: EncounterDefinition) -> void:
	if encounter == null:
		return
	_clear_detail()
	_detail_title.text = "遭遇　%s" % encounter.display_name
	_detail.add_child(_wrapped(encounter.summary, &"HintLabel"))
	var shown := {}
	for definition in encounter.enemies:
		if shown.has(definition.unit_id):
			continue
		shown[definition.unit_id] = true
		_detail.add_child(HSeparator.new())
		_add_unit(definition)


func _show_unit(definition: CombatantDefinition) -> void:
	if definition == null:
		return
	_clear_detail()
	_detail_title.text = "职业　%s" % definition.display_name if definition.is_player_class else "敌人　%s" % definition.display_name
	_add_unit(definition)


func _add_unit(definition: CombatantDefinition) -> void:
	var name_label := _label(definition.display_name, &"HeaderLabel")
	name_label.add_theme_color_override(&"font_color", definition.tint.lightened(0.25))
	_detail.add_child(name_label)
	_detail.add_child(_wrapped(definition.summary, &"HintLabel"))
	_detail.add_child(_wrapped("生命 %d　普攻 %d　射程 %s 米　移动上限 %s 米　速度 %s 米/秒" % [
		definition.max_health, definition.attack_damage, _meters(definition.attack_range),
		_meters(definition.move_distance), _meters(definition.move_speed),
	]))
	for passive in definition.passives:
		_detail.add_child(_wrapped("【%s】%s" % [passive.get("name", ""), passive.get("text", "")], &"SmallLabel"))
	for card in definition.cards:
		var timing := "瞬发" if card.action_timing == CardData.ActionTiming.INSTANT else "普通"
		var rest := "　休 %d" % card.cooldown_rounds if card.cooldown_rounds > 0 else ""
		var line := _wrapped("%s　〔%s%s〕\n%s" % [card.display_name, timing, rest, card.description], &"SmallLabel")
		_detail.add_child(line)


func _wrapped(text: String, variation: StringName = &"") -> Label:
	var label := _label(text, variation)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


func _meters(card_units: float) -> String:
	return String.num(card_units / 100.0, 2)

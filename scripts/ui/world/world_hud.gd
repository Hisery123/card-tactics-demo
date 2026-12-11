class_name WorldHUD
extends CanvasLayer
## Exploration HUD: zone name, resources, interaction prompt, toasts, and the
## shop / waypoint dialogs. Pure presentation; WorldScene3D drives it.

signal shop_buy_requested
signal waypoint_selected(index: int)
signal panels_closed

const PROMPT_IDLE := "右键点击地面移动"

@onready var zone_label: Label = %ZoneLabel
@onready var gold_label: Label = %GoldLabel
@onready var ore_label: Label = %OreLabel
@onready var supply_label: Label = %SupplyLabel
@onready var prompt_pill: Control = %PromptPill
@onready var prompt_label: Label = %PromptLabel
@onready var toast_container: VBoxContainer = %ToastContainer
@onready var modal_dim: ColorRect = %ModalDim
@onready var shop_panel: Control = %ShopPanel
@onready var shop_price_label: Label = %ShopPriceLabel
@onready var shop_result_label: Label = %ShopResultLabel
@onready var shop_buy_button: Button = %ShopBuyButton
@onready var shop_close_button: Button = %ShopCloseButton
@onready var waypoint_panel: Control = %WaypointPanel
@onready var waypoint_list: VBoxContainer = %WaypointList
@onready var waypoint_close_button: Button = %WaypointCloseButton
@onready var explore_tutorial: TutorialHint = %ExploreTutorial

var _resource_values: Dictionary = {}
var _prompt_tween: Tween


func _ready() -> void:
	shop_panel.visible = false
	waypoint_panel.visible = false
	modal_dim.visible = false
	shop_buy_button.pressed.connect(func() -> void: shop_buy_requested.emit())
	shop_close_button.pressed.connect(close_panels)
	waypoint_close_button.pressed.connect(close_panels)
	set_prompt("", false)
	explore_tutorial.show_once.call_deferred()


func set_zone_name(zone_name: String) -> void:
	zone_label.text = zone_name


## Updates the resource counters; counters pulse when a value changes.
func set_resources(gold: int, ore: int, supply: int) -> void:
	_set_resource(&"gold", gold_label, gold, "金币")
	_set_resource(&"ore", ore_label, ore, "矿石")
	_set_resource(&"supply", supply_label, supply, "补给")


func _set_resource(id: StringName, label: Label, value: int, display_name: String) -> void:
	var known := _resource_values.has(id)
	var previous := int(_resource_values.get(id, value))
	_resource_values[id] = value
	label.text = str(value)
	if not known or previous == value:
		return
	var delta := value - previous
	show_toast("%s %s%d" % [display_name, "+" if delta > 0 else "", delta], UIPalette.GOLD_BRIGHT if delta > 0 else UIPalette.DANGER)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(1.5, 1.5)
	label.create_tween().tween_property(label, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func set_prompt(target_name: String, interactive: bool) -> void:
	var text := "%s　·　右键互动" % target_name if interactive else PROMPT_IDLE
	if prompt_label.text == text:
		return
	prompt_label.text = text
	prompt_label.add_theme_color_override(&"font_color", UIPalette.GOLD_BRIGHT if interactive else UIPalette.PARCHMENT)
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	prompt_pill.modulate.a = 0.4
	_prompt_tween = create_tween()
	_prompt_tween.tween_property(prompt_pill, "modulate:a", 1.0, 0.18)


func show_toast(message: String, color: Color = UIPalette.PARCHMENT) -> void:
	var toast := PanelContainer.new()
	toast.theme_type_variation = &"HudPill"
	toast.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = message
	label.add_theme_color_override(&"font_color", color)
	toast.add_child(label)
	toast_container.add_child(toast)
	toast.modulate.a = 0.0
	var tween := toast.create_tween()
	tween.tween_property(toast, "modulate:a", 1.0, 0.2)
	tween.tween_interval(2.2)
	tween.tween_property(toast, "modulate:a", 0.0, 0.5)
	tween.tween_callback(toast.queue_free)


func is_panel_open() -> bool:
	return shop_panel.visible or waypoint_panel.visible


func open_shop(price: int) -> void:
	shop_price_label.text = str(price)
	shop_result_label.text = ""
	_open_modal(shop_panel)
	shop_buy_button.grab_focus()


func set_shop_result(message: String, success: bool) -> void:
	AudioManager.play_sfx(&"coin" if success else &"ui_deny")
	shop_result_label.text = message
	shop_result_label.add_theme_color_override(&"font_color", UIPalette.HEAL if success else UIPalette.DANGER)


## `entries` items: {name: String, enabled: bool, current: bool}.
func open_waypoints(entries: Array[Dictionary]) -> void:
	for child in waypoint_list.get_children():
		child.queue_free()
	for index in range(entries.size()):
		var entry := entries[index]
		var button := Button.new()
		var suffix := "（当前位置）" if bool(entry.get("current", false)) else "" if bool(entry.get("enabled", false)) else "（未激活）"
		button.text = "%s%s" % [str(entry.get("name", "")), suffix]
		button.disabled = not bool(entry.get("enabled", false)) or bool(entry.get("current", false))
		button.pressed.connect(func() -> void: waypoint_selected.emit(index))
		waypoint_list.add_child(button)
	_open_modal(waypoint_panel)
	waypoint_close_button.grab_focus()


func close_panels() -> void:
	if not is_panel_open():
		return
	shop_panel.visible = false
	waypoint_panel.visible = false
	modal_dim.visible = false
	panels_closed.emit()


func _open_modal(panel: Control) -> void:
	shop_panel.visible = false
	waypoint_panel.visible = false
	modal_dim.visible = true
	panel.visible = true
	panel.modulate.a = 0.0
	panel.pivot_offset = panel.size * 0.5
	panel.scale = Vector2(0.94, 0.94)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(panel, "modulate:a", 1.0, 0.15)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if is_panel_open() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close_panels()

class_name BattleResultOverlay
extends Control
## Victory / defeat screen. Emits `acknowledged` when the player continues.

signal acknowledged

@onready var dim: ColorRect = %Dim
@onready var content: Control = %Content
@onready var title_label: Label = %ResultTitle
@onready var subtitle_label: Label = %ResultSubtitle
@onready var detail_label: Label = %ResultDetail
@onready var continue_button: Button = %ContinueButton


func _ready() -> void:
	visible = false
	continue_button.pressed.connect(_on_continue_pressed)


func show_result(player_victory: bool, draw: bool, detail_text: String) -> void:
	if draw:
		title_label.text = "两败俱伤"
		subtitle_label.text = "双方同时倒下"
	elif player_victory:
		title_label.text = "胜 利"
		subtitle_label.text = "敌人已被击溃"
	else:
		title_label.text = "败 北"
		subtitle_label.text = "队伍全员倒下"
	var tint := UIPalette.GOLD if player_victory and not draw else Color("c9584c")
	title_label.add_theme_color_override(&"font_color", tint)
	detail_label.text = detail_text
	detail_label.visible = not detail_text.is_empty()
	continue_button.text = "继续" if player_victory and not draw else "重整旗鼓"
	visible = true
	dim.color.a = 0.0
	content.modulate.a = 0.0
	content.pivot_offset = content.size * 0.5
	content.scale = Vector2(0.9, 0.9)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(dim, "color:a", 0.62, 0.4)
	tween.tween_property(content, "modulate:a", 1.0, 0.35).set_delay(0.15)
	tween.tween_property(content, "scale", Vector2.ONE, 0.4).set_delay(0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	continue_button.grab_focus()


func _on_continue_pressed() -> void:
	if not visible:
		return
	visible = false
	acknowledged.emit()

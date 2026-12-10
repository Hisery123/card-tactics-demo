class_name BattleFeedbackLayer
extends Control
## Transient combat feedback: floating damage numbers, status call-outs and
## centre-screen announcements. Listens to existing combatant signals/state.

@export var float_distance: float = 70.0
@export var float_time: float = 1.0

@onready var announce_label: Label = %AnnounceLabel
@onready var announce_sub_label: Label = %AnnounceSubLabel
@onready var announce_root: Control = %AnnounceRoot

var _combatants: Array[Node3D] = []
var _last_health: Dictionary = {}
var _last_status_ids: Dictionary = {}
var _announce_tween: Tween
var _stagger: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	announce_root.modulate.a = 0.0


func bind_combatants(combatants: Array) -> void:
	for combatant: Node3D in combatants:
		if combatant == null or _combatants.has(combatant):
			continue
		_combatants.append(combatant)
		_last_health[combatant] = int(combatant.call("get_current_hp"))
		_last_status_ids[combatant] = [] as Array[StringName]
		combatant.connect("health_changed", _on_health_changed.bind(combatant))


func _process(_delta: float) -> void:
	for combatant in _combatants:
		if not CombatantStatus.is_alive(combatant):
			continue
		var ids: Array[StringName] = []
		for status in CombatantStatus.read(combatant):
			ids.append(status["id"])
			if not (_last_status_ids[combatant] as Array).has(status["id"]):
				spawn_floating_text(combatant, str(status["label"]), UIPalette.STATUS, 24)
		_last_status_ids[combatant] = ids


func _on_health_changed(current: int, _maximum: int, combatant: Node3D) -> void:
	var previous := int(_last_health.get(combatant, current))
	_last_health[combatant] = current
	var delta := current - previous
	if delta < 0:
		spawn_floating_text(combatant, str(delta), UIPalette.DAMAGE, 38 if -delta >= 6 else 32)
		if current <= 0:
			spawn_floating_text(combatant, "击倒", UIPalette.GOLD_BRIGHT, 26)
	elif delta > 0:
		spawn_floating_text(combatant, "+%d" % delta, UIPalette.HEAL, 30)


func spawn_floating_text(anchor: Node3D, message: String, color: Color, font_size: int) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_instance_valid(anchor) or not is_visible_in_tree():
		return
	var world_position := anchor.global_position + Vector3(0.0, 1.9, 0.0)
	if camera.is_position_behind(world_position):
		return
	# Stagger texts that spawn on the same unit in the same frame.
	var slot := int(_stagger.get(anchor, 0))
	_stagger[anchor] = slot + 1
	get_tree().create_timer(0.35).timeout.connect(func() -> void: _stagger[anchor] = maxi(int(_stagger.get(anchor, 1)) - 1, 0))
	var label := Label.new()
	label.text = message
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color(0.05, 0.02, 0.02, 0.95))
	label.add_theme_constant_override(&"outline_size", 8)
	add_child(label)
	label.reset_size()
	var screen := camera.unproject_position(world_position)
	label.position = screen - label.size * 0.5 + Vector2(randf_range(-14.0, 14.0), -30.0 * slot)
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2.ONE * 0.5
	var tween := label.create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "position:y", label.position.y - float_distance, float_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, float_time * 0.4).set_delay(float_time * 0.6)
	tween.chain().tween_callback(label.queue_free)


func announce(title: String, subtitle: String = "", hold: float = 0.9) -> void:
	if _announce_tween != null and _announce_tween.is_valid():
		_announce_tween.kill()
	announce_label.text = title
	announce_sub_label.text = subtitle
	announce_sub_label.visible = not subtitle.is_empty()
	announce_root.modulate.a = 0.0
	announce_root.scale = Vector2(1.15, 1.15)
	announce_root.pivot_offset = announce_root.size * 0.5
	_announce_tween = create_tween()
	_announce_tween.set_parallel(true)
	_announce_tween.tween_property(announce_root, "modulate:a", 1.0, 0.18)
	_announce_tween.tween_property(announce_root, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_announce_tween.chain().tween_interval(hold)
	_announce_tween.chain().tween_property(announce_root, "modulate:a", 0.0, 0.35)

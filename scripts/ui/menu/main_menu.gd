class_name MainMenu
extends Control
## Title screen: start the game, open settings, quit.

@export_file("*.tscn") var start_scene: String = "res://scenes/world/world_vertical_slice.tscn"
## Class select + forest enemy test battles.
@export_file("*.tscn") var trial_scene: String = "res://scenes/ui/menu/forest_trial_menu.tscn"
@export var fade_duration: float = 0.6

@onready var start_button: Button = %StartButton
@onready var trial_button: Button = %TrialButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var settings_panel: SettingsPanel = %SettingsPanel
@onready var menu_column: Control = %MenuColumn
@onready var fade: ColorRect = %Fade
@onready var version_label: Label = %VersionLabel
@onready var backdrop: ColorRect = %Backdrop

var _transitioning := false


func _ready() -> void:
	version_label.text = "v%s" % ProjectSettings.get_setting("application/config/version", "0.1.0")
	start_button.pressed.connect(_on_start_pressed)
	trial_button.pressed.connect(_on_trial_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	settings_panel.closed.connect(_on_settings_closed)
	resized.connect(_update_backdrop_aspect)
	_update_backdrop_aspect()
	# Mouse hover moves keyboard/gamepad focus too, so only one button glows.
	for button: Button in [start_button, trial_button, settings_button, quit_button]:
		button.mouse_entered.connect(button.grab_focus)
	start_button.grab_focus()
	fade.color.a = 1.0
	menu_column.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.tween_property(fade, "color:a", 0.0, fade_duration)
	tween.tween_property(menu_column, "modulate:a", 1.0, fade_duration).set_delay(fade_duration * 0.5)


func _update_backdrop_aspect() -> void:
	(backdrop.material as ShaderMaterial).set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))


func _on_start_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	WorldState.reset()
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, fade_duration)
	tween.tween_callback(get_tree().change_scene_to_file.bind(start_scene))


func _on_trial_pressed() -> void:
	if _transitioning:
		return
	_transitioning = true
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(fade, "color:a", 1.0, fade_duration * 0.6)
	tween.tween_callback(get_tree().change_scene_to_file.bind(trial_scene))


func _on_settings_pressed() -> void:
	menu_column.visible = false
	settings_panel.open()


func _on_settings_closed() -> void:
	menu_column.visible = true
	settings_button.grab_focus()


func _on_quit_pressed() -> void:
	get_tree().quit()

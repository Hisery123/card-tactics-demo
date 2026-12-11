class_name PauseMenu
extends CanvasLayer
## In-game pause menu (Esc): resume, settings, return to main menu, quit.
## Place it as an early child of a gameplay scene so gameplay nodes get the
## chance to consume Esc first (e.g. cancelling card targeting).

@export_file("*.tscn") var main_menu_scene: String = "res://scenes/ui/menu/main_menu.tscn"
@export_file("*.tscn") var restart_scene: String = "res://scenes/world/world_vertical_slice.tscn"

@onready var root: Control = %PauseRoot
@onready var menu_panel: Control = %MenuPanel
@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var restart_button: Button = %RestartButton
@onready var main_menu_button: Button = %MainMenuButton
@onready var quit_button: Button = %QuitButton
@onready var settings_panel: SettingsPanel = %SettingsPanel


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	root.visible = false
	resume_button.pressed.connect(close)
	settings_button.pressed.connect(_on_settings_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	settings_panel.closed.connect(_on_settings_closed)
	for button: Button in [resume_button, settings_button, restart_button, main_menu_button, quit_button]:
		button.mouse_entered.connect(button.grab_focus)


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel") or settings_panel.visible:
		return
	get_viewport().set_input_as_handled()
	if root.visible:
		close()
	else:
		open()


func open() -> void:
	get_tree().paused = true
	root.visible = true
	menu_panel.visible = true
	menu_panel.modulate.a = 0.0
	create_tween().tween_property(menu_panel, "modulate:a", 1.0, 0.15)
	resume_button.grab_focus()


func close() -> void:
	root.visible = false
	get_tree().paused = false


func _on_settings_pressed() -> void:
	menu_panel.visible = false
	settings_panel.open()


func _on_settings_closed() -> void:
	menu_panel.visible = true
	settings_button.grab_focus()


func _on_main_menu_pressed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(main_menu_scene)


func _on_restart_pressed() -> void:
	get_tree().paused = false
	WorldState.reset()
	get_tree().change_scene_to_file(restart_scene)

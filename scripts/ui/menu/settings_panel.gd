class_name SettingsPanel
extends Control
## Modal settings dialog. Reads and writes the `GameSettings` autoload only.

signal closed

@onready var display_option: OptionButton = %DisplayOption
@onready var vsync_toggle: CheckButton = %VsyncToggle
@onready var volume_slider: HSlider = %VolumeSlider
@onready var volume_value: Label = %VolumeValue
@onready var music_slider: HSlider = %MusicSlider
@onready var music_value: Label = %MusicValue
@onready var sfx_slider: HSlider = %SfxSlider
@onready var sfx_value: Label = %SfxValue
@onready var back_button: Button = %BackButton


func _ready() -> void:
	visible = false
	display_option.clear()
	display_option.add_item("窗口", GameSettings.DisplayMode.WINDOWED)
	display_option.add_item("全屏", GameSettings.DisplayMode.FULLSCREEN)
	display_option.item_selected.connect(_on_display_selected)
	vsync_toggle.toggled.connect(_on_vsync_toggled)
	volume_slider.value_changed.connect(_on_volume_changed)
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	sfx_slider.drag_ended.connect(func(_changed: bool) -> void: AudioManager.play_sfx(&"hit_impact"))
	back_button.pressed.connect(close)


func open() -> void:
	display_option.select(display_option.get_item_index(GameSettings.display_mode))
	vsync_toggle.set_pressed_no_signal(GameSettings.vsync_enabled)
	volume_slider.set_value_no_signal(GameSettings.master_volume * 100.0)
	music_slider.set_value_no_signal(GameSettings.music_volume * 100.0)
	sfx_slider.set_value_no_signal(GameSettings.sfx_volume * 100.0)
	_refresh_volume_label()
	visible = true
	back_button.grab_focus()


func close() -> void:
	if not visible:
		return
	GameSettings.save_settings()
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func _on_display_selected(index: int) -> void:
	GameSettings.display_mode = display_option.get_item_id(index) as GameSettings.DisplayMode


func _on_vsync_toggled(enabled: bool) -> void:
	GameSettings.vsync_enabled = enabled


func _on_volume_changed(value: float) -> void:
	GameSettings.master_volume = value / 100.0
	_refresh_volume_label()


func _on_music_changed(value: float) -> void:
	GameSettings.music_volume = value / 100.0
	_refresh_volume_label()


func _on_sfx_changed(value: float) -> void:
	GameSettings.sfx_volume = value / 100.0
	_refresh_volume_label()


func _refresh_volume_label() -> void:
	volume_value.text = "%d%%" % roundi(volume_slider.value)
	music_value.text = "%d%%" % roundi(music_slider.value)
	sfx_value.text = "%d%%" % roundi(sfx_slider.value)

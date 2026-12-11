extends Node
## Player-facing settings (autoload `GameSettings`).
## Owns loading, applying and saving of user://settings.cfg. UI only reads and
## writes the properties below; it never talks to DisplayServer/AudioServer.

signal changed

enum DisplayMode { WINDOWED, FULLSCREEN }

const SAVE_PATH := "user://settings.cfg"
const SECTION := "settings"

var display_mode: DisplayMode = DisplayMode.WINDOWED:
	set(value):
		display_mode = value
		_apply_display()
		changed.emit()
var vsync_enabled: bool = true:
	set(value):
		vsync_enabled = value
		_apply_display()
		changed.emit()
## Linear 0..1 volume of the Master bus.
var master_volume: float = 0.8:
	set(value):
		master_volume = clampf(value, 0.0, 1.0)
		_apply_audio()
		changed.emit()
## Linear 0..1 volume of the Music bus.
var music_volume: float = 0.7:
	set(value):
		music_volume = clampf(value, 0.0, 1.0)
		_apply_audio()
		changed.emit()
## Linear 0..1 volume of the SFX bus (sound effects and ambience).
var sfx_volume: float = 0.85:
	set(value):
		sfx_volume = clampf(value, 0.0, 1.0)
		_apply_audio()
		changed.emit()


func _ready() -> void:
	load_settings()


func load_settings() -> void:
	var config := ConfigFile.new()
	if config.load(SAVE_PATH) == OK:
		display_mode = clampi(int(config.get_value(SECTION, "display_mode", display_mode)), 0, DisplayMode.size() - 1) as DisplayMode
		vsync_enabled = bool(config.get_value(SECTION, "vsync_enabled", vsync_enabled))
		master_volume = float(config.get_value(SECTION, "master_volume", master_volume))
		music_volume = float(config.get_value(SECTION, "music_volume", music_volume))
		sfx_volume = float(config.get_value(SECTION, "sfx_volume", sfx_volume))
	else:
		_apply_audio()


func save_settings() -> void:
	var config := ConfigFile.new()
	config.set_value(SECTION, "display_mode", int(display_mode))
	config.set_value(SECTION, "vsync_enabled", vsync_enabled)
	config.set_value(SECTION, "master_volume", master_volume)
	config.set_value(SECTION, "music_volume", music_volume)
	config.set_value(SECTION, "sfx_volume", sfx_volume)
	var error := config.save(SAVE_PATH)
	if error != OK:
		push_warning("GameSettings: could not save %s (error %d)" % [SAVE_PATH, error])


func _apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var want_fullscreen := display_mode == DisplayMode.FULLSCREEN
	var is_fullscreen := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if want_fullscreen != is_fullscreen:
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN if want_fullscreen else DisplayServer.WINDOW_MODE_MAXIMIZED)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)


func _apply_audio() -> void:
	_set_bus_volume(&"Master", master_volume)
	_set_bus_volume(&"Music", music_volume)
	_set_bus_volume(&"SFX", sfx_volume)


func _set_bus_volume(bus_name: StringName, linear: float) -> void:
	var bus := AudioServer.get_bus_index(bus_name)
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, linear <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(linear, 0.001)))

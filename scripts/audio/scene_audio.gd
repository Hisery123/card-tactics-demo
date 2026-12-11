class_name SceneAudio
extends Node
## Chooses the music and ambience for a scene. If the parent reports a game
## mode (WorldScene3D), combat switches to `combat_music` and back.

@export var music: StringName = &""
@export var ambience: StringName = &""
@export var combat_music: StringName = &""


func _ready() -> void:
	_apply(false)
	var parent := get_parent()
	if parent != null and parent.has_signal(&"game_mode_changed"):
		parent.connect(&"game_mode_changed", _on_game_mode_changed)


func _on_game_mode_changed(mode: int) -> void:
	_apply(mode != 0)


func _apply(in_combat: bool) -> void:
	AudioManager.play_music(combat_music if in_combat and not combat_music.is_empty() else music)
	AudioManager.play_ambience(ambience)

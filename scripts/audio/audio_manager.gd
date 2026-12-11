extends Node
## Central audio playback (autoload `AudioManager`).
## - Music and ambience: one looping track each, cross-faded on change.
## - SFX: a small pool of players; cues are looked up in the AudioLibrary.
## - UI: buttons added anywhere in the tree get a click sound automatically.
## Buses: Music, SFX, Ambience (routed through SFX); volumes are owned by
## GameSettings.

const LIBRARY_PATH := "res://resources/audio/audio_library.tres"
const SFX_VOICES := 10

var library: AudioLibrary
var current_music: StringName = &""
var current_ambience: StringName = &""

var _music_players: Array[AudioStreamPlayer] = []
var _active_music: int = 0
var _ambience_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _next_voice: int = 0
var _last_played_msec: Dictionary = {}
var _music_tween: Tween
var _duck_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	library = load(LIBRARY_PATH) as AudioLibrary
	for index in 2:
		_music_players.append(_make_player(&"Music"))
	_ambience_player = _make_player(&"Ambience")
	for index in SFX_VOICES:
		_sfx_players.append(_make_player(&"SFX"))
	get_tree().node_added.connect(_on_node_added)


func _exit_tree() -> void:
	# Release streams before shutdown so nothing is reported as still in use.
	for tween: Tween in [_music_tween, _duck_tween]:
		if tween != null and tween.is_valid():
			tween.kill()
	for player: AudioStreamPlayer in _music_players + _sfx_players + [_ambience_player]:
		player.stop()
		player.stream = null
	library = null


func _make_player(bus: StringName) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus
	add_child(player)
	return player


## Cross-fades to a looping music cue. An empty id fades the music out.
func play_music(id: StringName, fade_seconds: float = 1.2) -> void:
	if id == current_music:
		return
	current_music = id
	var outgoing := _music_players[_active_music]
	_active_music = 1 - _active_music
	var incoming := _music_players[_active_music]
	if _music_tween != null and _music_tween.is_valid():
		_music_tween.kill()
	_music_tween = create_tween().set_parallel(true)
	_music_tween.tween_property(outgoing, "volume_db", -60.0, fade_seconds)
	_music_tween.chain().tween_callback(outgoing.stop)
	var stream := _looping(library.music.get(id) as AudioStream) if library != null and not id.is_empty() else null
	if stream == null:
		return
	incoming.stream = stream
	incoming.volume_db = -60.0
	incoming.play()
	create_tween().tween_property(incoming, "volume_db", 0.0, fade_seconds)


func play_ambience(id: StringName, fade_seconds: float = 1.5) -> void:
	if id == current_ambience:
		return
	current_ambience = id
	var stream := _looping(library.ambience.get(id) as AudioStream) if library != null and not id.is_empty() else null
	var tween := create_tween()
	tween.tween_property(_ambience_player, "volume_db", -60.0, fade_seconds * 0.5)
	tween.tween_callback(func() -> void:
		_ambience_player.stop()
		if stream != null:
			_ambience_player.stream = stream
			_ambience_player.play())
	if stream != null:
		tween.tween_property(_ambience_player, "volume_db", 0.0, fade_seconds * 0.5)


## Plays a one-shot cue. Identical cues closer together than `min_interval`
## seconds are dropped, so many simultaneous hits do not stack into noise.
func play_sfx(id: StringName, volume_db: float = 0.0, pitch_variation: float = 0.05, min_interval: float = 0.05) -> void:
	if library == null or id.is_empty():
		return
	var stream := library.sfx.get(id) as AudioStream
	if stream == null:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played_msec.get(id, -100000)) < int(min_interval * 1000.0):
		return
	_last_played_msec[id] = now
	var player := _sfx_players[_next_voice]
	_next_voice = (_next_voice + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	player.play()


## Plays a short musical sting (victory, defeat...) and dips the music under it.
func play_stinger(id: StringName, duck_db: float = -14.0) -> void:
	if library == null:
		return
	var stream := library.music.get(id) as AudioStream
	if stream == null:
		return
	var player := _sfx_players[_next_voice]
	_next_voice = (_next_voice + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = 0.0
	player.pitch_scale = 1.0
	player.play()
	var bus := AudioServer.get_bus_index(&"Music")
	if bus < 0:
		return
	if _duck_tween != null and _duck_tween.is_valid():
		_duck_tween.kill()
	_duck_tween = create_tween()
	_duck_tween.tween_method(_set_music_duck, 0.0, duck_db, 0.2)
	_duck_tween.tween_interval(maxf(stream.get_length() - 1.0, 0.5))
	_duck_tween.tween_method(_set_music_duck, duck_db, 0.0, 1.2)


func _set_music_duck(value_db: float) -> void:
	for player in _music_players:
		if player.playing and player == _music_players[_active_music]:
			player.volume_db = value_db


func _looping(stream: AudioStream) -> AudioStream:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	return stream


func _on_node_added(node: Node) -> void:
	if node is CardView:
		(node as CardView).pressed.connect(play_sfx.bind(&"card_select"))
	elif node is BaseButton:
		(node as BaseButton).pressed.connect(play_sfx.bind(&"ui_click"))

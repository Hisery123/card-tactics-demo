extends Node3D
## Review scene: every character variant plays through all animation states.
## Run scenes/characters/character_showcase.tscn (F6), or record it with
## tools/cloud/record_character_showcase.sh.

const STATES: Array[StringName] = [&"idle", &"walk", &"run", &"attack", &"cast", &"hit", &"death"]
const STATE_LABELS := {&"idle": "Idle 待机", &"walk": "Walk 行走（被减速时）", &"run": "Run 奔跑", &"attack": "Attack 普通攻击",
	&"cast": "Cast 技能施放", &"hit": "Hit 受击", &"death": "Death 死亡"}

@export var variants: Array[PackedScene] = []
@export var seconds_per_state: float = 1.7
@export var spacing: float = 2.3

@onready var state_label: Label = %StateLabel
@onready var name_row: HBoxContainer = %NameRow

var _visuals: Array[CharacterVisual3D] = []
var _state_index: int = -1
var _elapsed: float = 0.0


func _ready() -> void:
	for index in range(variants.size()):
		# Stand-in for the actor: unit origins sit 1.1 m above the ground.
		var holder := Node3D.new()
		add_child(holder)
		holder.position = Vector3((float(index) - float(variants.size() - 1) * 0.5) * spacing, 1.1, 0.0)
		var visual := variants[index].instantiate() as CharacterVisual3D
		holder.add_child(visual)
		visual.rotation_degrees.y = 18.0
		_visuals.append(visual)
		var label := Label.new()
		label.text = visual.loadout.display_name if visual.loadout != null else visual.name
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.theme_type_variation = &"BannerLabel"
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_row.add_child(label)
	_advance.call_deferred()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= seconds_per_state:
		_elapsed = 0.0
		_advance()


func _advance() -> void:
	_state_index = (_state_index + 1) % STATES.size()
	var state := STATES[_state_index]
	state_label.text = str(STATE_LABELS[state])
	for visual in _visuals:
		visual.reset_state()
		match state:
			&"walk":
				visual.play_walk()
			&"run":
				visual.play_run()
			&"attack":
				visual.play_attack()
			&"cast":
				visual.play_cast()
			&"hit":
				visual.play_hit()
			&"death":
				visual.play_death()

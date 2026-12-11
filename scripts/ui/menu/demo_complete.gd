extends Control
## End-of-demo screen: summary of the run plus restart / main menu / quit.

@export_file("*.tscn") var game_scene: String = "res://scenes/world/world_vertical_slice.tscn"
@export_file("*.tscn") var main_menu_scene: String = "res://scenes/ui/menu/main_menu.tscn"
@export var objective_list: DemoObjectiveList = preload("res://resources/world/flow/demo_objectives.tres")

@onready var summary_label: Label = %SummaryLabel
@onready var restart_button: Button = %RestartButton
@onready var menu_button: Button = %MenuButton
@onready var quit_button: Button = %QuitButton
@onready var content: Control = %Content
@onready var backdrop: ColorRect = %Backdrop


func _ready() -> void:
	WorldState.play_time_running = false
	var seconds := int(WorldState.play_time_seconds)
	summary_label.text = "用时　%d 分 %02d 秒\n金币　%d　　矿石　%d\n宝箱　%d / %d　　矿脉　%d / %d" % [
		seconds / 60, seconds % 60, WorldState.gold, int(WorldState.resources.get(&"ore", 0)),
		WorldState.opened_chests.size(), objective_list.total_chests,
		WorldState.harvested_resource_nodes.size(), objective_list.total_ore_nodes]
	restart_button.pressed.connect(_on_restart_pressed)
	menu_button.pressed.connect(func() -> void: get_tree().change_scene_to_file(main_menu_scene))
	quit_button.pressed.connect(func() -> void: get_tree().quit())
	resized.connect(_update_backdrop_aspect)
	_update_backdrop_aspect()
	AudioManager.play_ambience(&"")
	AudioManager.play_music(&"music_menu", 2.5)
	AudioManager.play_stinger(&"stinger_demo_complete")
	content.modulate.a = 0.0
	create_tween().tween_property(content, "modulate:a", 1.0, 1.2)
	restart_button.grab_focus()


func _update_backdrop_aspect() -> void:
	(backdrop.material as ShaderMaterial).set_shader_parameter("aspect", size.x / maxf(size.y, 1.0))


func _on_restart_pressed() -> void:
	WorldState.reset()
	get_tree().change_scene_to_file(game_scene)

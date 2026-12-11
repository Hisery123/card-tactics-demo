class_name ObjectiveTracker
extends PanelContainer
## HUD panel with the current demo objective and side-goal counters.

@export var objective_list: DemoObjectiveList = preload("res://resources/world/flow/demo_objectives.tres")

@onready var progress_label: Label = %ProgressLabel
@onready var objective_label: Label = %ObjectiveLabel
@onready var side_label: Label = %SideLabel

var _shown_title: String = ""


func _ready() -> void:
	WorldState.state_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var current := objective_list.get_current()
	var done := objective_list.get_completed_count()
	progress_label.text = "主线目标　%d / %d" % [done, objective_list.objectives.size()]
	var title := current.title if current != null else "Demo 目标已全部完成"
	objective_label.text = title
	side_label.text = "宝箱 %d / %d　　矿脉 %d / %d" % [
		WorldState.opened_chests.size(), objective_list.total_chests,
		WorldState.harvested_resource_nodes.size(), objective_list.total_ore_nodes]
	if not _shown_title.is_empty() and title != _shown_title:
		AudioManager.play_sfx(&"objective")
		pivot_offset = size * 0.5
		var tween := create_tween()
		tween.tween_property(self, "scale", Vector2(1.06, 1.06), 0.12)
		tween.tween_property(self, "scale", Vector2.ONE, 0.25)
	_shown_title = title

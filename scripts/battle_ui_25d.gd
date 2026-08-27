class_name BattleUI25D
extends CanvasLayer


@export var player_path: NodePath = NodePath("../Player3D")
@export var targeting_controller_path: NodePath = NodePath(
	"../TargetingController3D"
)

@onready var hand_manager: HandManager = (
	$UIRoot/BottomBar/MainVBox/HandContainer
)
@onready var status_label: Label = (
	$UIRoot/BottomBar/MainVBox/StatusLabel
)
@onready var player_3d: Node3D = get_node(player_path)
@onready var targeting_controller: TargetingController3D = get_node(
	targeting_controller_path
)


func _ready() -> void:
	hand_manager.card_selected.connect(_on_card_selected)
	targeting_controller.aim_state_changed.connect(
		_on_aim_state_changed
	)
	targeting_controller.targeting_cancelled.connect(
		_on_targeting_cancelled
	)
	_set_idle_status()


func _on_card_selected(_card_data: CardData) -> void:
	var selected_card_data := hand_manager.get_selected_card_data()
	if selected_card_data == null:
		targeting_controller.cancel_targeting()
		_set_idle_status()
		return

	targeting_controller.begin_targeting(
		selected_card_data,
		player_3d
	)
	status_label.text = "瞄准：%s｜再次点击或 Esc 取消" % (
		selected_card_data.display_name
	)


func _on_aim_state_changed(state: Dictionary) -> void:
	hand_manager.update_selected_aim_preview(state)


func _on_targeting_cancelled() -> void:
	hand_manager.clear_selection()
	_set_idle_status()


func _set_idle_status() -> void:
	status_label.text = "点击卡牌开始 3D 瞄准"

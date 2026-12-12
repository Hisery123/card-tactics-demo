class_name PredictionGhostManager3D
extends Node3D


const MAX_GHOSTS: int = 2

@export var player_path: NodePath = NodePath("../Player3D")
@export var planning_controller_path: NodePath = NodePath(
	"../PlanningController3D"
)
@export var targeting_controller_path: NodePath = NodePath(
	"../TargetingController3D"
)
@export var ghost_scene: PackedScene = preload(
	"res://scenes/predicted_position_ghost_3d.tscn"
)
@export var route_scene: PackedScene = preload(
	"res://scenes/movement_route_preview_3d.tscn"
)

var player: Player25D
var planning_controller: PlanningController3D
@onready var targeting_controller: TargetingController3D = get_node(
	targeting_controller_path
)

var ghosts: Array[PredictedPositionGhost3D] = []
var routes: Array[MovementRoutePreview3D] = []


func _ready() -> void:
	_create_ghosts()
	_create_routes()
	bind_sources(
		get_node(player_path) as Player25D,
		get_node(planning_controller_path) as PlanningController3D
	)
	targeting_controller.aim_state_changed.connect(_on_aim_state_changed)
	targeting_controller.targeting_cancelled.connect(
		_on_targeting_cancelled
	)
	call_deferred(&"refresh_from_plan")


func bind_sources(
	new_player: Player25D,
	new_planning_controller: PlanningController3D
) -> void:
	if planning_controller != null:
		if planning_controller.command_planned.is_connected(_on_command_planned):
			planning_controller.command_planned.disconnect(_on_command_planned)
		if planning_controller.command_removed.is_connected(_on_command_removed):
			planning_controller.command_removed.disconnect(_on_command_removed)
		if planning_controller.planning_cleared.is_connected(clear_all_visuals):
			planning_controller.planning_cleared.disconnect(clear_all_visuals)
	player = new_player
	planning_controller = new_planning_controller
	if planning_controller != null:
		planning_controller.command_planned.connect(_on_command_planned)
		planning_controller.command_removed.connect(_on_command_removed)
		planning_controller.planning_cleared.connect(clear_all_visuals)
	refresh_from_plan()


func _create_ghosts() -> void:
	for _index in range(MAX_GHOSTS):
		var ghost = ghost_scene.instantiate()
		if not ghost is PredictedPositionGhost3D:
			if ghost != null:
				ghost.queue_free()
			continue
		add_child(ghost)
		ghost.hide_ghost()
		ghosts.append(ghost)


func _create_routes() -> void:
	for _index in range(MAX_GHOSTS):
		var route = route_scene.instantiate()
		if not route is MovementRoutePreview3D:
			if route != null:
				route.queue_free()
			continue
		add_child(route)
		route.hide_route()
		routes.append(route)


func refresh_from_plan() -> void:
	clear_all_visuals()
	if not is_instance_valid(player) or planning_controller == null:
		return
	var plan := planning_controller.get_beat_plan(0)
	if plan == null:
		return

	var predicted_position := player.global_position
	var commands := plan.get_commands()
	for command_index in range(mini(commands.size(), MAX_GHOSTS)):
		var command := commands[command_index]
		if command == null or command.card_data == null:
			continue
		match command.card_data.effect_type:
			CardData.EffectType.ABILITY:
				if command.extra_data.has("predicted_end"):
					var ability_origin := predicted_position
					predicted_position = command.extra_data["predicted_end"]
					_show_route(
						command_index,
						PackedVector3Array([ability_origin, predicted_position])
					)
					_show_ghost(command_index, predicted_position)
			CardData.EffectType.MOVE:
				if command.has_target_position:
					var route_origin := predicted_position
					predicted_position = command.get_target_position_3d()
					_show_route(
						command_index,
						PackedVector3Array([
							route_origin,
							predicted_position,
						])
					)
					_show_ghost(command_index, predicted_position)
			CardData.EffectType.TELEPORT:
				if command.has_aim_intent_3d:
					var card_range := command.card_data.range_distance
					if command.card_data.move_distance > 0.0:
						card_range = command.card_data.move_distance
					var world_range := CardSpatial3D.card_distance_to_world(
						card_range
					)
					var predicted_distance := minf(
						command.aim_requested_distance,
						world_range
					)
					predicted_position += (
						command.aim_direction_3d * predicted_distance
					)
				elif command.has_target_position:
					predicted_position = command.get_target_position_3d()
				_show_ghost(command_index, predicted_position)


func _show_ghost(command_index: int, world_position: Vector3) -> void:
	if command_index < 0 or command_index >= ghosts.size():
		return
	ghosts[command_index].show_at(world_position, command_index)


func _show_route(
	command_index: int,
	route_points: PackedVector3Array
) -> void:
	if command_index < 0 or command_index >= routes.size():
		return
	routes[command_index].set_route_points(route_points)


func clear_all_ghosts() -> void:
	for ghost in ghosts:
		ghost.hide_ghost()


func clear_all_routes() -> void:
	for route in routes:
		route.hide_route()


func clear_all_visuals() -> void:
	clear_all_ghosts()
	clear_all_routes()


func _on_command_planned(
	_beat_index: int,
	_command: CardCommand
) -> void:
	refresh_from_plan()


func _on_command_removed(
	_beat_index: int,
	_command: CardCommand
) -> void:
	refresh_from_plan()


func _on_aim_state_changed(state: Dictionary) -> void:
	refresh_from_plan()
	if (
		not bool(state.get("active", false))
		or targeting_controller.current_card == null
		or not targeting_controller.has_target_position_3d()
	):
		return
	var effect_type := targeting_controller.current_card.effect_type
	if effect_type not in [
		CardData.EffectType.MOVE,
		CardData.EffectType.TELEPORT,
	]:
		return
	var plan := planning_controller.get_beat_plan(0)
	if plan == null:
		return
	var command_index := plan.get_command_count()
	var effective_target := targeting_controller.get_target_position_3d()
	_show_ghost(command_index, effective_target)
	if effect_type == CardData.EffectType.MOVE:
		_show_route(
			command_index,
			PackedVector3Array([
				targeting_controller.get_planning_origin_3d(),
				effective_target,
			])
	)


func _on_targeting_cancelled() -> void:
	refresh_from_plan()

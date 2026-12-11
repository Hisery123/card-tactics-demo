class_name WorldScene3D
extends Node3D

signal game_mode_changed(mode: GameMode)

enum GameMode { EXPLORATION, COMBAT }

@export var zone_data: ZoneData
@export var party_avatar_path: NodePath = NodePath("PartyAvatar3D")
@export var camera_path: NodePath = NodePath("CameraRig/Camera3D")
@export var camera_rig_path: NodePath = NodePath("CameraRig")
@export var waypoint_paths: Array[NodePath] = []
@export_flags_3d_physics var ground_mask: int = 1
@export_flags_3d_physics var interactable_mask: int = 8
@export var ray_length: float = 1000.0

@onready var party_avatar: PartyAvatar3D = get_node(party_avatar_path)
@onready var camera: Camera3D = get_node(camera_path)
@onready var camera_rig: Node3D = get_node(camera_rig_path)
@onready var hud: WorldHUD = $WorldHUD

var hovered_interactable: Interactable3D
var active_shop: Shop3D
var active_waypoint: Waypoint3D
var waypoints: Array[Waypoint3D] = []
var camera_offset: Vector3
var game_mode: GameMode = GameMode.EXPLORATION


func _ready() -> void:
	if zone_data != null:
		WorldState.current_zone_id = zone_data.zone_id
		WorldState.story_flags[StringName("visited_%s" % zone_data.zone_id)] = true
	WorldState.play_time_running = true
	for path in waypoint_paths:
		var waypoint := get_node(path) as Waypoint3D
		if waypoint != null:
			waypoints.append(waypoint)
	for node in get_tree().get_nodes_in_group(&"world_interactable"):
		if node is Shop3D:
			node.shop_requested.connect(_open_shop)
		if node is Waypoint3D:
			node.waypoint_menu_requested.connect(_open_waypoint_menu)
			node.waypoint_activated.connect(_on_waypoint_activated)
	WorldState.state_changed.connect(_update_hud)
	hud.shop_buy_requested.connect(_buy_shop_service)
	hud.waypoint_selected.connect(_teleport_to_waypoint)
	hud.panels_closed.connect(_on_hud_panels_closed)
	camera_offset = camera_rig.global_position - party_avatar.global_position
	_spawn_party()
	_update_hud()


func _process(_delta: float) -> void:
	if game_mode != GameMode.EXPLORATION:
		return
	camera_rig.global_position = party_avatar.global_position + camera_offset
	var hit := _raycast(get_viewport().get_mouse_position(), interactable_mask)
	var next_hover := hit.get("collider") as Interactable3D
	_set_hovered(next_hover)


func _unhandled_input(event: InputEvent) -> void:
	if game_mode != GameMode.EXPLORATION:
		return
	if not (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed):
		return
	if hud.is_panel_open():
		return
	var interaction_hit := _raycast(event.position, interactable_mask)
	var interactable := interaction_hit.get("collider") as Interactable3D
	if interactable != null:
		party_avatar.move_to(interactable.global_position, interactable)
		get_viewport().set_input_as_handled()
		return
	var ground_hit := _raycast(event.position, ground_mask)
	if not ground_hit.is_empty():
		party_avatar.move_to(ground_hit.get("position", party_avatar.global_position))
		get_viewport().set_input_as_handled()


func _raycast(screen_position: Vector2, mask: int) -> Dictionary:
	var origin := camera.project_ray_origin(screen_position)
	var end := origin + camera.project_ray_normal(screen_position) * ray_length
	var query := PhysicsRayQueryParameters3D.create(origin, end, mask)
	return camera.get_world_3d().direct_space_state.intersect_ray(query)


func _set_hovered(interactable: Interactable3D) -> void:
	if hovered_interactable == interactable:
		return
	if is_instance_valid(hovered_interactable):
		hovered_interactable.set_highlighted(false)
	hovered_interactable = interactable
	if is_instance_valid(hovered_interactable):
		hovered_interactable.set_highlighted(true)
		hud.set_prompt(hovered_interactable.get_interaction_prompt(), true)
	else:
		hud.set_prompt("", false)


func set_game_mode(mode: GameMode) -> void:
	if game_mode == mode:
		return
	game_mode = mode
	if mode == GameMode.COMBAT:
		_set_hovered(null)
		_close_panels()
	hud.visible = mode == GameMode.EXPLORATION
	game_mode_changed.emit(game_mode)


func is_exploration_active() -> bool:
	return game_mode == GameMode.EXPLORATION


func _spawn_party() -> void:
	var wanted := WorldState.next_spawn_id
	if wanted.is_empty():
		wanted = &"party_spawn"
	for spawn in get_tree().get_nodes_in_group(&"world_spawn"):
		if StringName(spawn.get_meta(&"spawn_id", &"")) == wanted:
			party_avatar.global_position = spawn.global_position
			break
	WorldState.next_spawn_id = &""


func _open_shop(shop: Shop3D) -> void:
	active_shop = shop
	hud.open_shop(shop.service_price)


func _buy_shop_service() -> void:
	if active_shop == null:
		return
	if WorldState.spend_gold(active_shop.service_price):
		WorldState.add_resource(&"debug_supply", 1)
		hud.set_shop_result("购买成功", true)
	else:
		hud.set_shop_result("金币不足", false)


func _open_waypoint_menu(waypoint: Waypoint3D) -> void:
	active_waypoint = waypoint
	var entries: Array[Dictionary] = []
	for target in waypoints:
		entries.append({
			"name": target.interaction_name,
			"enabled": WorldState.has_flag(WorldState.activated_waypoints, target.waypoint_id),
			"current": target == active_waypoint,
		})
	hud.open_waypoints(entries)


func _on_waypoint_activated(waypoint: Waypoint3D) -> void:
	hud.show_toast("%s 已激活" % waypoint.interaction_name, UIPalette.GOLD_BRIGHT)


func _teleport_to_waypoint(index: int) -> void:
	if index < 0 or index >= waypoints.size():
		return
	var target := waypoints[index]
	if not WorldState.has_flag(WorldState.activated_waypoints, target.waypoint_id):
		return
	AudioManager.play_sfx(&"teleport")
	party_avatar.global_position = target.get_spawn_position()
	party_avatar.stop_movement()
	_close_panels()


func _close_panels() -> void:
	hud.close_panels()
	_on_hud_panels_closed()


func _on_hud_panels_closed() -> void:
	active_shop = null
	active_waypoint = null


func _update_hud() -> void:
	hud.set_zone_name(zone_data.display_name if zone_data != null else str(WorldState.current_zone_id))
	hud.set_resources(
		WorldState.gold,
		int(WorldState.resources.get(&"ore", 0)),
		int(WorldState.resources.get(&"debug_supply", 0))
	)

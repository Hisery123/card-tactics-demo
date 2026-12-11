class_name WorldCombatController
extends Node

@export var world_scene_path: NodePath = NodePath("..")
@export var party_avatar_path: NodePath = NodePath("../PartyAvatar3D")
@export var world_camera_path: NodePath = NodePath("../CameraRig/Camera3D")
@export var combat_container_path: NodePath = NodePath("../CombatSystem")
@export var combat_session_scene: PackedScene

@onready var world_scene: WorldScene3D = get_node(world_scene_path)
@onready var party_avatar: PartyAvatar3D = get_node(party_avatar_path)
@onready var world_camera: Camera3D = get_node(world_camera_path)
@onready var combat_container: Node3D = get_node(combat_container_path)

var active_encounter: Encounter3D
var combat_session: Node3D
var battle_manager: BattleManager25D
var combat_end_pending: bool = false


func _ready() -> void:
	for node in get_tree().get_nodes_in_group(&"world_encounter"):
		var encounter := node as Encounter3D
		if encounter != null and encounter.in_place_combat:
			encounter.combat_requested.connect(start_combat)
	_prepare_combat_session()


func start_combat(encounter: Encounter3D) -> void:
	if active_encounter != null or encounter == null or combat_session == null:
		return
	active_encounter = encounter
	var battle_ui := combat_session.get_node_or_null("BattleUI25D") as BattleUI25D
	if battle_ui != null:
		battle_ui.result_detail_text = "战利品　　金币 +%d　　矿石 +%d" % [encounter.reward_gold, encounter.reward_ore]
	world_scene.set_game_mode(WorldScene3D.GameMode.COMBAT)
	party_avatar.set_exploration_enabled(false)
	world_camera.current = false
	combat_session.position = Vector3(encounter.global_position.x, 0.0, encounter.global_position.z)
	encounter.set_members_combat_active(true)
	_configure_encounter_positions(combat_session, encounter)
	_set_session_active(true)


func _prepare_combat_session() -> void:
	if combat_session_scene == null or combat_session != null:
		return
	combat_session = combat_session_scene.instantiate() as Node3D
	combat_session.name = "RuntimeCombatSession"
	_remove_sandbox_environment(combat_session)
	combat_container.add_child(combat_session)
	battle_manager = combat_session.get_node("BattleManager25D") as BattleManager25D
	battle_manager.battle_state_changed.connect(_on_battle_state_changed)
	_set_session_active(false)


func _remove_sandbox_environment(session: Node3D) -> void:
	for child_name in [&"Ground", &"DirectionalLight3D", &"BattleReturnAdapter25D", &"PauseMenu"]:
		var child := session.get_node_or_null(NodePath(child_name))
		if child != null:
			child.free()


func _configure_encounter_positions(session: Node3D, encounter: Encounter3D) -> void:
	var approach := encounter.global_position - party_avatar.global_position
	approach.y = 0.0
	if approach.length() <= 0.001:
		approach = Vector3.FORWARD
	else:
		approach = approach.normalized()
	var party_right := Vector3(-approach.z, 0.0, approach.x)
	var party_y := party_avatar.global_position.y
	var player_one := session.get_node("Player3D") as Node3D
	var player_two := session.get_node("Player3D2") as Node3D
	player_one.global_position = party_avatar.global_position + party_right * 0.55
	player_two.global_position = party_avatar.global_position - party_right * 0.75
	player_one.global_position.y = party_y
	player_two.global_position.y = party_y
	for world_enemy in encounter.get_members():
		var combat_enemy := session.get_node_or_null(NodePath(world_enemy.combatant_node_name)) as Node3D
		if combat_enemy != null:
			combat_enemy.global_transform = world_enemy.global_transform


func _set_session_active(active: bool) -> void:
	combat_session.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	combat_session.visible = active
	var combat_camera := combat_session.get_node("CameraRig/Camera3D") as Camera3D
	combat_camera.current = active
	var battle_ui := combat_session.get_node("BattleUI25D") as CanvasLayer
	battle_ui.visible = active
	var party_frames := combat_session.get_node("PartyFrames") as CanvasLayer
	party_frames.visible = true
	for combatant in battle_manager.player_combatants:
		combatant.visible = active
		combatant.collision_layer = 2 if active else 0
	for combatant in battle_manager.enemy_combatants:
		combatant.visible = active
		combatant.collision_layer = 4 if active else 0


func _on_battle_state_changed() -> void:
	if combat_end_pending or battle_manager == null or not battle_manager.get_is_battle_ended():
		return
	combat_end_pending = true
	var player_victory := false
	for combatant in battle_manager.player_combatants:
		if is_instance_valid(combatant) and combatant.is_alive():
			player_victory = true
			break
	var battle_ui := combat_session.get_node_or_null("BattleUI25D")
	if battle_ui != null and battle_ui.has_signal(&"result_acknowledged"):
		await battle_ui.result_acknowledged
	call_deferred(&"_finish_combat", player_victory)


func _finish_combat(player_victory: bool) -> void:
	if active_encounter == null:
		return
	var party_return_position := _get_party_return_position(active_encounter)
	if player_victory:
		active_encounter.mark_cleared()
	else:
		active_encounter.reset_after_defeat()
	_set_session_active(false)
	# Every battle starts from a fresh session (as it already did after a defeat
	# and when entering another zone), so one scene can hold several encounters.
	combat_session.queue_free()
	combat_session = null
	battle_manager = null
	call_deferred(&"_prepare_combat_session")
	party_avatar.global_position = party_return_position
	party_avatar.set_exploration_enabled(true)
	world_camera.current = true
	world_scene.set_game_mode(WorldScene3D.GameMode.EXPLORATION)
	active_encounter = null
	combat_end_pending = false


func _get_party_return_position(encounter: Encounter3D) -> Vector3:
	var accumulated := Vector3.ZERO
	var survivor_count := 0
	for combatant in battle_manager.player_combatants:
		if is_instance_valid(combatant) and combatant.is_alive():
			accumulated += combatant.global_position
			survivor_count += 1
	if survivor_count > 0:
		var result := accumulated / float(survivor_count)
		result.y = party_avatar.global_position.y
		return result
	return Vector3(
		encounter.global_position.x - 3.5,
		party_avatar.global_position.y,
		encounter.global_position.z + 2.5
	)

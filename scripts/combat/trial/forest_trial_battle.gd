class_name ForestTrialBattle
extends Battlefield25D
## Forest battlefield whose roster is built from ForestTrialConfig: one or two
## heroes of any class against an encounter preset. The stock units of the
## inherited battlefield are replaced before any node becomes ready, so every
## existing manager, HUD and presentation node works unchanged.

const STOCK_NODES: Array[String] = [
	"Player3D", "Player3D2", "Enemy3D", "EnemyRanged", "EnemyController",
	"EnemyAIController3D", "EnemyAIRanged", "EnemyAIController",
]
const HERO_NAMES: Array[String] = ["Player3D", "Player3D2"]
const HERO_SPAWNS: Array[Vector3] = [Vector3(-5.0, 1.1, 2.0), Vector3(-5.0, 1.1, -2.0)]
const ENEMY_SPAWNS: Array[Vector3] = [
	Vector3(5.0, 1.1, 0.0), Vector3(6.5, 1.1, -3.0), Vector3(6.5, 1.1, 3.0), Vector3(8.0, 1.1, 0.0),
]
const MENU_SCENE := "res://scenes/ui/menu/forest_trial_menu.tscn"

@export var catalog: CombatCatalog = preload("res://resources/combat/forest_catalog.tres")
## Tests set these before adding the scene to skip ForestTrialConfig.
var hero_ids_override: Array[StringName] = []
var encounter_override: EncounterDefinition
## Fixed positions for reproducible tests (index-aligned with the roster).
var hero_positions_override: Array[Vector3] = []
var enemy_positions_override: Array[Vector3] = []

var ability_system: AbilitySystem
var heroes: Array[Player25D] = []
var enemies: Array[Enemy25D] = []
var _built: bool = false
var _summon_count: int = 0


func _notification(what: int) -> void:
	# Rebuilt when the scene is attached to its parent, i.e. before any node
	# enters the tree, so the new units become ready in normal child order.
	if what == NOTIFICATION_PARENTED and not _built:
		_built = true
		_build_roster()


func _ready() -> void:
	ability_system.unit_factory = _spawn_summon
	var battle_ui := get_node_or_null("BattleUI25D")
	if battle_ui != null:
		battle_ui.connect(&"result_acknowledged", _on_result_acknowledged)
	_build_trial_bar()


func _build_roster() -> void:
	var insert_at := get_node("Player3D").get_index()
	for node_name in STOCK_NODES:
		var stock := get_node_or_null(node_name)
		if stock != null:
			remove_child(stock)
			stock.free()
	# Nodes become ready in the order they were added, so everything after the
	# unit slot is detached and re-attached behind the new roster.
	var tail: Array[Node] = []
	for child in get_children():
		if child.get_index() >= insert_at:
			tail.append(child)
	for child in tail:
		remove_child(child)

	ability_system = AbilitySystem.new()
	ability_system.name = "AbilitySystem"
	add_child(ability_system)

	var hero_ids := hero_ids_override if not hero_ids_override.is_empty() else ForestTrialConfig.hero_ids
	var encounter := encounter_override
	if encounter == null:
		encounter = catalog.find_encounter(ForestTrialConfig.encounter_id)
	if encounter == null:
		encounter = catalog.encounters[0]

	var hero_names: Array[String] = []
	for index in range(mini(hero_ids.size(), HERO_NAMES.size())):
		var definition := catalog.find_unit(hero_ids[index])
		if definition == null:
			definition = catalog.classes[0]
		var label := definition.display_name
		if hero_ids.size() > 1 and hero_ids[0] == hero_ids[1]:
			label = "%s %s" % [definition.display_name, "甲" if index == 0 else "乙"]
		var hero := CombatRoster.create_unit(definition, true, HERO_NAMES[index], label) as Player25D
		hero.position = hero_positions_override[index] if index < hero_positions_override.size() else HERO_SPAWNS[index]
		add_child(hero)
		heroes.append(hero)
		hero_names.append(HERO_NAMES[index])

	var enemy_names: Array[String] = []
	var ai_names: Array[String] = []
	var counts := {}
	for definition in encounter.enemies:
		counts[definition.unit_id] = int(counts.get(definition.unit_id, 0)) + 1
	var seen := {}
	for index in range(encounter.enemies.size()):
		var definition := encounter.enemies[index]
		seen[definition.unit_id] = int(seen.get(definition.unit_id, 0)) + 1
		var label := definition.display_name
		if int(counts[definition.unit_id]) > 1:
			label = "%s %d" % [definition.display_name, int(seen[definition.unit_id])]
		var node_name := "Enemy3D" if index == 0 else "Enemy3D%d" % (index + 1)
		var enemy := CombatRoster.create_unit(definition, false, node_name, label) as Enemy25D
		enemy.position = (
			enemy_positions_override[index] if index < enemy_positions_override.size()
			else ENEMY_SPAWNS[index % ENEMY_SPAWNS.size()]
		)
		add_child(enemy)
		enemies.append(enemy)
		enemy_names.append(node_name)
	for enemy_name in enemy_names:
		var ai := CombatRoster.create_ai(enemy_name, hero_names)
		add_child(ai)
		ai_names.append(str(ai.name))
	var preview := AbilityPreview3D.new()
	preview.name = "AbilityPreview3D"
	add_child(preview)

	for child in tail:
		if heroes.size() < 2 and child.name == &"PlanningControllerHero2":
			child.free()
			continue
		child.owner = null
		add_child(child)
		child.owner = self

	var manager := get_node("BattleManager25D")
	var planning_names: Array[String] = ["PlanningController3D", "PlanningControllerHero2"]
	planning_names.resize(heroes.size())
	manager.set("player_combatant_paths", _paths(hero_names))
	manager.set("enemy_combatant_paths", _paths(enemy_names))
	manager.set("player_planning_controller_paths", _paths(planning_names))
	manager.set("enemy_ai_controller_paths", _paths(ai_names))
	var battle_ui := get_node("BattleUI25D")
	battle_ui.set("player_paths", _paths(hero_names))
	battle_ui.set("planning_controller_paths", _paths(planning_names))
	var interaction := get_node_or_null("WorldUnitInteraction3D")
	if interaction != null:
		interaction.set("combatant_paths", _paths(hero_names + enemy_names))


func _paths(names: Array[String]) -> Array[NodePath]:
	var paths: Array[NodePath] = []
	for node_name in names:
		paths.append(NodePath("../" + node_name))
	return paths


## Summoned units join the battle immediately but only plan from next round.
func _spawn_summon(definition: CombatantDefinition, world_position: Vector3, _summoner: CombatUnit3D) -> CombatUnit3D:
	_summon_count += 1
	var node_name := "Summon%d" % _summon_count
	var enemy := CombatRoster.create_unit(definition, false, node_name, "%s·召%d" % [definition.display_name, _summon_count]) as Enemy25D
	enemy.position = Vector3(world_position.x, 1.1, world_position.z)
	add_child(enemy)
	var hero_names: Array[String] = []
	for hero in heroes:
		hero_names.append(str(hero.name))
	var ai := CombatRoster.create_ai(node_name, hero_names)
	add_child(ai)
	enemies.append(enemy)
	(get_node("BattleManager25D") as BattleManager25D).register_enemy(enemy, ai)
	return enemy


# ---------- Retry / return ----------

func _build_trial_bar() -> void:
	var layer := CanvasLayer.new()
	layer.name = "TrialBar"
	layer.layer = 6
	add_child(layer)
	var bar := HBoxContainer.new()
	bar.theme = load("res://resources/ui/fantasy_theme.tres")
	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.offset_left = -170.0
	bar.offset_right = 170.0
	bar.offset_top = 8.0
	bar.add_theme_constant_override(&"separation", 12)
	layer.add_child(bar)
	for entry: Array in [["重新开始", restart], ["更换阵容", return_to_menu]]:
		var button := Button.new()
		button.text = entry[0]
		button.custom_minimum_size = Vector2(150.0, 34.0)
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(entry[1])
		bar.add_child(button)


func restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func return_to_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)


func _on_result_acknowledged(_player_victory: bool) -> void:
	return_to_menu()

class_name CombatRoster
extends RefCounted
## Builds combatant nodes from definitions (trial line-ups and summons), with
## the same child layout the hand-authored battlefield units use.

const HEALTH_BAR: PackedScene = preload("res://scenes/ui/unit_health_bar_3d.tscn")
const HIGHLIGHT: PackedScene = preload("res://scenes/unit_highlight_3d.tscn")
const AI_SCRIPT: Script = preload("res://scripts/combat/ai/unit_ai_controller.gd")
const BODY_HEIGHT := 1.1


static func create_unit(definition: CombatantDefinition, is_player: bool, node_name: String, label: String = "") -> CombatUnit3D:
	var unit: CombatUnit3D = Player25D.new() if is_player else Enemy25D.new()
	unit.name = node_name
	unit.collision_layer = 2 if is_player else 4
	unit.collision_mask = 1
	unit.add_to_group(&"player_3d" if is_player else &"enemy_3d")
	unit.label_override = label
	# Applied now so HUD nodes that become ready first read the real stats.
	unit.apply_definition(definition)
	if definition.visual_scene != null:
		var visual := definition.visual_scene.instantiate() as Node3D
		visual.name = "BardVisual3D" if is_player else "VisualRoot"
		visual.scale *= definition.visual_scale
		# Models face +Z; heroes start looking at the enemy side (+X), enemies at the heroes.
		visual.rotation_degrees.y = 90.0 if is_player else -90.0
		unit.add_child(visual)
	var shape := CollisionShape3D.new()
	shape.name = "CollisionShape3D"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.55
	capsule.height = 2.2
	shape.shape = capsule
	unit.add_child(shape)
	var ring := ShapeVisual3D.build(CombatGeometry.circle(Vector3(0.0, -BODY_HEIGHT, 0.0), 0.62), definition.tint, 0.3, true)
	ring.name = "ClassRing3D"
	unit.add_child(ring)
	var bar := HEALTH_BAR.instantiate() as Node3D
	bar.name = "UnitHealthBar3D"
	bar.position = Vector3(0.0, 2.45, 0.0)
	unit.add_child(bar)
	var highlight := HIGHLIGHT.instantiate()
	highlight.name = "UnitHighlight3D"
	unit.add_child(highlight)
	return unit


static func create_ai(enemy_name: String, player_names: Array[String]) -> EnemyAIController3D:
	var ai := AI_SCRIPT.new() as EnemyAIController3D
	ai.name = "AI_" + enemy_name
	ai.enemy_path = NodePath("../" + enemy_name)
	var paths: Array[NodePath] = []
	for player_name in player_names:
		paths.append(NodePath("../" + player_name))
	ai.player_paths = paths
	return ai

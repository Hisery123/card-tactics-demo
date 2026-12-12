extends Node3D
## Review scene for the forest_v1 characters: five classes in the front row,
## five enemies behind, all playing the seven base states and then each one's
## own feature actions (taken from the cards that use them).
## Run scenes/characters/forest_character_showcase.tscn (F6) or record it with
## tools/characters/record_forest_showcase.sh.

const BASE_STEPS: Array = [["Idle 待机", &"idle"], ["Walk 行走", &"walk"], ["Run 奔跑", &"run"], ["Attack 普通攻击", &"attack"],
	["Cast 技能施放", &"cast"], ["Hit 受击", &"hit"]]

@export var catalog: CombatCatalog = preload("res://resources/combat/forest_catalog.tres")
@export var seconds_per_step: float = 1.9
@export var feature_steps: int = 5

var _entries: Array[Dictionary] = []
var _step: int = -1
var _elapsed: float = 0.0
var _title: Label


func _ready() -> void:
	_build_stage()
	var rows: Array = [catalog.classes, catalog.enemies]
	for row in range(rows.size()):
		var definitions: Array = rows[row]
		for index in range(definitions.size()):
			var definition: CombatantDefinition = definitions[index]
			var holder := Node3D.new()
			add_child(holder)
			holder.position = Vector3((float(index) - float(definitions.size() - 1) * 0.5) * 3.1, 1.1, 1.9 - row * 4.2)
			var visual := definition.visual_scene.instantiate() as CharacterVisual3D
			holder.add_child(visual)
			visual.rotation_degrees.y = 24.0
			var label := Label3D.new()
			label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			label.font_size = 40
			label.pixel_size = 0.0065
			label.outline_size = 12
			label.no_depth_test = true
			label.position = Vector3(0.0, -0.95, 1.35)
			holder.add_child(label)
			_entries.append({"definition": definition, "visual": visual, "label": label, "features": _features(definition)})
	_advance.call_deferred()


func _features(definition: CombatantDefinition) -> Array[String]:
	var names: Array[String] = []
	for card in definition.cards:
		var candidates: Array = [card.ability_params.get("animation", ""), card.ability_params.get("charge_animation", "")]
		for form: Dictionary in card.ability_params.get("forms", []):
			candidates.append(form.get("animation", ""))
		for candidate: String in candidates:
			if candidate not in ["", "none", "Attack", "Cast"] and not names.has(candidate):
				names.append(candidate)
	return names


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= seconds_per_step:
		_elapsed = 0.0
		_advance()


func _advance() -> void:
	var total := BASE_STEPS.size() + feature_steps + 1
	_step = (_step + 1) % total
	for entry in _entries:
		var visual: CharacterVisual3D = entry["visual"]
		var definition: CombatantDefinition = entry["definition"]
		var action := ""
		visual.reset_state()
		if _step < BASE_STEPS.size():
			var state: StringName = BASE_STEPS[_step][1]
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
		elif _step < total - 1:
			var features: Array[String] = entry["features"]
			var index := _step - BASE_STEPS.size()
			if index < features.size():
				action = features[index]
				visual.play_action(action)
		else:
			visual.play_death()
		(entry["label"] as Label3D).text = definition.display_name if action.is_empty() else "%s\n%s" % [definition.display_name, action]
	if _step < BASE_STEPS.size():
		_title.text = str(BASE_STEPS[_step][0])
	elif _step < total - 1:
		_title.text = "特色动作 %d / %d" % [_step - BASE_STEPS.size() + 1, feature_steps]
	else:
		_title.text = "Death 死亡"


func _build_stage() -> void:
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.16, 0.19, 0.18)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.78, 0.8, 0.86)
	environment.environment.ambient_light_energy = 0.7
	add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 40)
	ground.mesh = plane
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.3, 0.36, 0.27)
	ground.material_override = material
	add_child(ground)
	var camera := Camera3D.new()
	add_child(camera)
	camera.fov = 34.0
	camera.position = Vector3(0.0, 9.6, 12.4)
	camera.look_at(Vector3(0.0, 0.7, -0.6))
	camera.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	_title = Label.new()
	_title.theme = load("res://resources/ui/fantasy_theme.tres")
	_title.theme_type_variation = &"HeaderLabel"
	_title.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_title.offset_top = 18.0
	_title.grow_horizontal = Control.GROW_DIRECTION_BOTH
	layer.add_child(_title)

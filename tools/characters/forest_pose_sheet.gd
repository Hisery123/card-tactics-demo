extends SceneTree
## Renders one pose sheet per forest character: every animation sampled at a
## few moments, seen from the battle camera angle. For visual review of
## skinning, proportions, facing and weapon handling.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 1800x900 \
##       --script res://tools/characters/forest_pose_sheet.gd -- <out_dir> [name ...]

const NAMES := ["webweaver_ranger", "tide_ranger", "pact_arbalest", "gloom_stalker", "deathknell_inquisitor",
	"bandit_raider", "bandit_archer", "timber_wolf", "wolf_alpha", "dryad"]
const COLUMNS := 7

var closeup: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var names: Array = args.slice(1) if args.size() > 1 else NAMES
	if names.size() > 0 and str(names[0]).begins_with("closeup"):
		# closeup:<Anim>@<fraction>,<Anim>@<fraction>,...  then names
		for entry: String in str(names[0]).trim_prefix("closeup:").split(","):
			closeup.append([StringName(entry.get_slice("@", 0)), float(entry.get_slice("@", 1))])
		names = names.slice(1) if names.size() > 1 else NAMES
	for name: String in names:
		await _sheet(name, out_dir)
	quit()


func _sheet(name: String, out_dir: String) -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var environment := WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_COLOR
	environment.environment.background_color = Color(0.2, 0.23, 0.22)
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color(0.8, 0.82, 0.86)
	environment.environment.ambient_light_energy = 0.75
	stage.add_child(environment)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.2
	stage.add_child(sun)
	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 40)
	floor_mesh.mesh = plane
	var floor_material := StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.32, 0.36, 0.3)
	floor_mesh.material_override = floor_material
	stage.add_child(floor_mesh)
	var scene: PackedScene = load("res://scenes/characters/forest/%s_visual_3d.tscn" % name)
	var probe := scene.instantiate()
	stage.add_child(probe)
	await process_frame
	var player: AnimationPlayer = probe.find_children("*", "AnimationPlayer", true, false)[0]
	var samples: Array = []
	for animation_name in player.get_animation_list():
		var length := player.get_animation(animation_name).length
		var fractions: Array = [0.5] if animation_name in [&"Idle"] else ([0.0, 0.25] if animation_name in [&"Walk", &"Run"] else [0.3, 0.5, 0.75])
		if animation_name == &"Death":
			fractions = [0.4, 1.0]
		for fraction: float in fractions:
			samples.append([animation_name, fraction * length])
	if not closeup.is_empty():
		samples = []
		for entry: Array in closeup:
			if player.has_animation(entry[0]):
				samples.append([entry[0], float(entry[1]) * player.get_animation(entry[0]).length])
	probe.queue_free()
	var rows := ceili(float(samples.size()) / COLUMNS)
	var spacing := Vector2(2.9, 4.4)
	for index in range(samples.size()):
		var visual := scene.instantiate() as Node3D
		visual.set_script(null)
		stage.add_child(visual)
		var column := index % COLUMNS
		var row := index / COLUMNS
		var in_row := mini(samples.size(), COLUMNS)
		visual.position = Vector3((column - (in_row - 1) * 0.5) * spacing.x, 0.0, (row - (rows - 1) * 0.5) * spacing.y)
		# Three-quarter view: the character faces towards the lower right.
		visual.rotation_degrees.y = float(OS.get_environment("SHEET_YAW")) if OS.has_environment("SHEET_YAW") else 55.0
		var instance_player: AnimationPlayer = visual.find_children("*", "AnimationPlayer", true, false)[0]
		instance_player.play(samples[index][0])
		instance_player.seek(samples[index][1], true)
		instance_player.pause()
		var label := Label3D.new()
		label.text = "%s %.2f" % [samples[index][0], samples[index][1]]
		label.font_size = 30
		label.pixel_size = 0.008
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = visual.position + Vector3(0, 0.05, 1.2)
		stage.add_child(label)
	var camera := Camera3D.new()
	stage.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(rows * 3.3 + 0.6, COLUMNS * spacing.x * 0.5 + 0.5)
	if not closeup.is_empty():
		camera.size = maxf(rows * 3.0, minf(samples.size(), COLUMNS) * spacing.x * 0.62)
	camera.position = Vector3(0, 30, 36)
	camera.look_at(Vector3(0, 1.0, 0.0))
	camera.current = true
	for index in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("saved %s/%s.png (%d samples)" % [out_dir, name, samples.size()])
	stage.queue_free()
	await process_frame

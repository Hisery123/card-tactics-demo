extends SceneTree
## Renders a head-and-shoulders portrait of a character visual scene to PNG.
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 512x512 \
##     --script res://tools/ui/render_portrait.gd -- <scene.tscn> <out.png> [yaw_degrees]
## Used for HUD portraits; rerun when a character model changes.

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var yaw := deg_to_rad(float(args[2])) if args.size() > 2 else 0.0
	root.transparent_bg = true
	var world := Node3D.new()
	root.add_child(world)
	var model := (load(args[0]) as PackedScene).instantiate() as Node3D
	world.add_child(model)
	model.rotation.y = yaw
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, 35, 0)
	key.light_energy = 1.5
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, -120, 0)
	fill.light_energy = 0.6
	fill.light_color = Color(0.7, 0.8, 1.0)
	world.add_child(fill)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.5, 0.6)
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)
	for i in 5:
		await process_frame
	var bounds := AABB()
	var first := true
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	var top := bounds.position.y + bounds.size.y
	var focus := Vector3(bounds.get_center().x, top - bounds.size.y * 0.15, bounds.get_center().z)
	var frame_height := bounds.size.y
	# Prefer the head bone, so hats and weapons do not push the face out of frame.
	var skeletons := model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var skeleton := skeletons[0] as Skeleton3D
		var head := skeleton.find_bone("head")
		var root_bone := skeleton.find_bone("root")
		if head < 0 and skeleton.find_bone("q_head") >= 0:
			# Quadrupeds: frame the head and shoulders from the front quarter.
			var muzzle := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("q_head")).origin
			frame_height = bounds.size.y * 1.45
			focus = muzzle + Vector3(0.0, -frame_height * 0.08, -frame_height * 0.12)
		if head >= 0:
			var head_position := skeleton.global_transform * skeleton.get_bone_global_pose(head).origin
			var feet := skeleton.global_transform * skeleton.get_bone_global_pose(maxi(root_bone, 0)).origin
			frame_height = (head_position.y - feet.y) * 1.2
			focus = head_position + Vector3(0.0, frame_height * 0.06, 0.0)
	var camera := Camera3D.new()
	camera.fov = 28.0
	world.add_child(camera)
	camera.global_position = focus + Vector3(0.25, 0.05, 1.0).normalized() * frame_height * 0.86
	camera.look_at(focus)
	camera.current = true
	for i in 10:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var side := mini(image.get_width(), image.get_height())
	image = image.get_region(Rect2i((image.get_width() - side) / 2, (image.get_height() - side) / 2, side, side))
	image.resize(256, 256, Image.INTERPOLATE_LANCZOS)
	image.save_png(args[1])
	print("render_portrait: bounds=", bounds, " saved ", args[1])
	quit()

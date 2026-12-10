extends SceneTree
## Renders a scene for N frames and saves a PNG. Use via tools/cloud/screenshot.sh.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	change_scene_to_file(args[0])
	for i in int(args[2]) if args.size() > 2 else 30:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(args[1])
	quit()

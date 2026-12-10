extends SceneTree
## Headless project health check: loads every script, resource and scene, and
## instantiates each scene once. Exits non-zero if anything fails to load.
##   godot --headless --script res://tools/cloud/check_project.gd

const SKIP_DIRS := ["res://.godot", "res://build", "res://tmp_cloud_verify"]


func _initialize() -> void:
	# Deferred so project autoloads (e.g. WorldState) are registered first.
	_run.call_deferred()


func _run() -> void:
	var paths: Array[String] = []
	_collect("res://", paths)
	var failures: Array[String] = []
	var counts := {"gd": 0, "tres": 0, "tscn": 0}
	for path in paths:
		var extension := path.get_extension()
		if OS.has_environment("CHECK_VERBOSE"):
			print("loading ", path)
		var resource: Resource = ResourceLoader.load(path)
		if resource == null:
			failures.append(path)
			continue
		if resource is GDScript and not (resource as GDScript).can_instantiate():
			failures.append(path + " (script does not compile)")
			continue
		if resource is PackedScene:
			var node: Node = (resource as PackedScene).instantiate()
			if node == null:
				failures.append(path + " (instantiate failed)")
				continue
			node.free()
		counts[extension] += 1
	print("check_project: scripts=%d resources=%d scenes=%d failures=%d" % [
		counts["gd"], counts["tres"], counts["tscn"], failures.size()])
	for failure in failures:
		printerr("check_project FAILED: " + failure)
	quit(1 if not failures.is_empty() else 0)


func _collect(dir_path: String, out: Array[String]) -> void:
	if SKIP_DIRS.has(dir_path.trim_suffix("/")):
		return
	for sub in DirAccess.get_directories_at(dir_path):
		if not sub.begins_with("."):
			_collect(dir_path.path_join(sub), out)
	for file in DirAccess.get_files_at(dir_path):
		if file.get_extension() in ["gd", "tres", "tscn"]:
			out.append(dir_path.path_join(file))

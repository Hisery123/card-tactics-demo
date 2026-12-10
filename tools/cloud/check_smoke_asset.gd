extends SceneTree
## Verifies the Blender smoke-test GLB imported into Godot with its mesh,
## material, skeleton and animation intact.
##   godot --headless --script res://tools/cloud/check_smoke_asset.gd

const ASSET := "res://tmp_cloud_verify/smoke_rigged_pillar.glb"


func _init() -> void:
	var scene := ResourceLoader.load(ASSET) as PackedScene
	if scene == null:
		printerr("check_smoke_asset FAILED: cannot load " + ASSET)
		quit(1)
		return
	var root := scene.instantiate()
	var meshes := root.find_children("*", "MeshInstance3D", true, false)
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	var players := root.find_children("*", "AnimationPlayer", true, false)
	var problems: Array[String] = []
	if meshes.is_empty():
		problems.append("no MeshInstance3D")
	elif (meshes[0] as MeshInstance3D).mesh.surface_get_material(0) == null:
		problems.append("mesh has no material")
	elif (meshes[0] as MeshInstance3D).skin == null:
		problems.append("mesh has no skin")
	if skeletons.is_empty() or (skeletons[0] as Skeleton3D).get_bone_count() != 2:
		problems.append("expected a 2-bone Skeleton3D")
	if players.is_empty() or not (players[0] as AnimationPlayer).has_animation("sway"):
		problems.append("expected AnimationPlayer with 'sway'")
	if problems.is_empty():
		var mesh_instance := meshes[0] as MeshInstance3D
		print("check_smoke_asset: OK face_vertices=%d bones=%d animations=%s material=%s" % [
			mesh_instance.mesh.get_faces().size(),
			(skeletons[0] as Skeleton3D).get_bone_count(),
			(players[0] as AnimationPlayer).get_animation_list(),
			mesh_instance.mesh.surface_get_material(0).resource_name])
	for problem in problems:
		printerr("check_smoke_asset FAILED: " + problem)
	root.free()
	quit(1 if not problems.is_empty() else 0)

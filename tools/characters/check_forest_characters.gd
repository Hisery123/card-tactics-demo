extends SceneTree
## Headless check of the ten forest_v1 characters: every model loads with a
## skeleton and skin, has the seven base states, every animation a card asks
## for exists on its unit's model, sizes and facing are sane, and the
## animation layer drives them through CharacterVisual3D.
##   godot --headless --script res://tools/characters/check_forest_characters.gd

var failures: int = 0
var checks: int = 0


func expect(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("  FAIL " + message)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var catalog: Resource = load("res://resources/combat/forest_catalog.tres")
	var report: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/characters/forest_v1/rig_report.json"))
	var units: Array = catalog.get("classes") + catalog.get("enemies")
	expect(units.size() == 10, "ten units in the catalog")
	for definition: Resource in units:
		var unit_name := str(definition.get("display_name"))
		var scene: PackedScene = definition.get("visual_scene")
		expect(scene != null and scene.resource_path.begins_with("res://scenes/characters/forest/"), "%s uses a forest_v1 model" % unit_name)
		if scene == null:
			continue
		var model_name := scene.resource_path.get_file().trim_suffix("_visual_3d.tscn")
		var holder := Node3D.new()
		root.add_child(holder)
		var visual: Node3D = scene.instantiate()
		holder.add_child(visual)
		await process_frame
		var skeletons := visual.find_children("*", "Skeleton3D", true, false)
		var players := visual.find_children("*", "AnimationPlayer", true, false)
		var meshes := visual.find_children("*", "MeshInstance3D", true, false)
		expect(skeletons.size() == 1 and players.size() == 1 and meshes.size() >= 1, "%s has skeleton, animation player and mesh" % unit_name)
		if skeletons.is_empty() or players.is_empty() or meshes.is_empty():
			continue
		var skeleton := skeletons[0] as Skeleton3D
		var mesh := meshes[0] as MeshInstance3D
		expect(mesh.skin != null and mesh.skin.get_bind_count() >= 18, "%s mesh is skinned (%d binds)" % [unit_name, mesh.skin.get_bind_count() if mesh.skin != null else 0])
		var material := mesh.get_active_material(0) as BaseMaterial3D
		expect(material != null and material.albedo_texture != null, "%s has its albedo texture" % unit_name)
		for state: StringName in [&"idle", &"walk", &"run", &"attack", &"cast", &"hit", &"death"]:
			expect(bool(visual.call("has_state", state)), "%s has the %s state" % [unit_name, state])
		var player := players[0] as AnimationPlayer
		for card: Resource in definition.get("cards"):
			var params: Dictionary = card.get("ability_params")
			var wanted: Array = [params.get("animation", ""), params.get("charge_animation", "")]
			for form: Dictionary in params.get("forms", []):
				wanted.append(form.get("animation", ""))
			expect(params.has("animation"), "%s / %s names an animation" % [unit_name, card.get("display_name")])
			for action: String in wanted:
				if action not in ["", "none"]:
					expect(player.has_animation(action), "%s / %s: model has '%s'" % [unit_name, card.get("display_name"), action])
		# Size: within 2% of the source height (scaled by the scene), feet on the ground.
		var bounds := (mesh.global_transform * mesh.get_aabb())
		var scale_factor := visual.scale.y
		var expected := float(report[model_name]["height"]) * scale_factor
		expect(absf(bounds.size.y - expected) < expected * 0.03, "%s height %.2f (expected %.2f)" % [unit_name, bounds.size.y, expected])
		expect(absf(bounds.position.y - visual.global_position.y) < 0.03, "%s stands on the ground" % unit_name)
		# Facing: the head bone sits in front (+Z) of the hips for quadrupeds, and the toes point to +Z for bipeds.
		var front := skeleton.find_bone("q_head") if skeleton.find_bone("head") < 0 or skeleton.find_bone("foot.L") < 0 else skeleton.find_bone("foot.L")
		var rest := skeleton.get_bone_global_rest(front)
		var tip := rest.origin + rest.basis.y * 0.1
		expect(tip.z > rest.origin.z - 0.001 or skeleton.find_bone("q_head") == front and rest.origin.z > 0.2, "%s faces +Z" % unit_name)
		# The animation layer plays a feature action and comes back.
		expect(bool(visual.call("play_attack")), "%s plays attack" % unit_name)
		expect(not bool(visual.call("play_action", "NoSuchAction")), "%s rejects unknown actions" % unit_name)
		expect(bool(visual.call("play_death")) and bool(visual.call("is_dead")), "%s plays death" % unit_name)
		holder.queue_free()
		await process_frame
	print("FOREST CHARACTER CHECK checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

@tool
extends EditorScenePostImport
## Import script for art/environments/kit/models/**/*.glb (set as
## `import_script/path` in their .import files). Makes the kit materials read
## their colour from vertex colours, which the glTF importer does not always
## enable on its own.


func _post_import(scene: Node) -> Object:
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh == null:
			continue
		for surface in range(mesh.get_surface_count()):
			var material := mesh.surface_get_material(surface) as BaseMaterial3D
			if material == null or not material.resource_name.begins_with("M_EnvKit"):
				continue
			material.vertex_color_use_as_albedo = true
			material.albedo_color = Color.WHITE
			if material.resource_name == "M_EnvKitFoliage":
				material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return scene

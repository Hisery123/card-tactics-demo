class_name TargetingVisual
extends RefCounted

static func range_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/vfx_range.gdshader")
	return material

## A swept sphere projects as a capsule on XZ. Draw each lane separately;
## the gaps between volley arrows are NOT damage areas. Unit collision radius
## and first-body occlusion still belong to physics, not the preview.
static func lanes(card: CardData) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var count := maxi(card.projectile_count, 1)
	var length := CardSpatial3D.card_distance_to_world(card.range_distance)
	var radius := maxf(CardSpatial3D.card_width_to_world(card.projectile_width) * 0.5, 0.02)
	for lane in count:
		var angle := 0.0 if count == 1 else deg_to_rad(-card.spread_angle_total * 0.5 + card.spread_angle_total * float(lane) / float(count - 1))
		var outline: Array[Vector3] = []
		for index in 17:
			var a := PI * float(index) / 16.0
			outline.append(Vector3(cos(a) * radius, 0, sin(a) * radius).rotated(Vector3.UP, angle))
		for index in 17:
			var a := PI + PI * float(index) / 16.0
			outline.append(Vector3(cos(a) * radius, 0, -length + sin(a) * radius).rotated(Vector3.UP, angle))
		var center := Vector3(0, 0, -length * 0.5).rotated(Vector3.UP, angle)
		for index in outline.size():
			vertices.append_array(PackedVector3Array([center, outline[index], outline[(index + 1) % outline.size()]]))
			colors.append_array(PackedColorArray([Color(1, 0.73, 0.25, 0.16), Color(1, 0.73, 0.25, 0.48), Color(1, 0.73, 0.25, 0.48)]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func lane_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material

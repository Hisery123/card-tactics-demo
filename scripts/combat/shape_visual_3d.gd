class_name ShapeVisual3D
extends RefCounted
## Builds flat ground meshes for CombatGeometry shapes (previews, telegraphs,
## battlefield objects). Placeholder-grade but readable: fill + bright outline.

const SEGMENTS := 40
const LIFT := 0.07


static func material(color: Color) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	result.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	result.cull_mode = BaseMaterial3D.CULL_DISABLED
	result.albedo_color = color
	result.no_depth_test = false
	result.render_priority = 1
	return result


## Node showing one shape. Positions are global; add the node anywhere.
## local = true keeps the node in its parent's space (moving objects).
static func build(shape: Dictionary, color: Color, fill_alpha: float = 0.22, local: bool = false) -> Node3D:
	var root := Node3D.new()
	root.top_level = not local
	var outline := _outline_points(shape)
	if outline.is_empty():
		return root
	var fill := MeshInstance3D.new()
	fill.mesh = _fan_mesh(outline)
	fill.material_override = material(Color(color, fill_alpha))
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill.add_to_group(&"vfx_no_flash")
	root.add_child(fill)
	var edge := MeshInstance3D.new()
	edge.mesh = _ribbon_mesh(outline, 0.05)
	edge.material_override = material(Color(color, minf(color.a * 0.95 + 0.25, 1.0)))
	edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	edge.add_to_group(&"vfx_no_flash")
	root.add_child(edge)
	return root


static func dashed_line(a: Vector3, b: Vector3, color: Color, width: float = 0.06) -> Node3D:
	var root := Node3D.new()
	root.top_level = true
	var instance := MeshInstance3D.new()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := CombatGeometry.flat(b - a)
	var length := offset.length()
	if length > 0.01:
		var dir := offset / length
		var side := Vector3(-dir.z, 0.0, dir.x) * width * 0.5
		var cursor := 0.0
		while cursor < length:
			var start := a + dir * cursor
			var finish := a + dir * minf(cursor + 0.28, length)
			_quad(tool, start - side, start + side, finish + side, finish - side)
			cursor += 0.46
	instance.mesh = tool.commit()
	instance.material_override = material(color)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(instance)
	return root


static func label(text: String, color: Color, height: float = 0.9, size: int = 40) -> Label3D:
	var result := Label3D.new()
	result.text = text
	result.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	result.font_size = size
	result.pixel_size = 0.008
	result.outline_size = 10
	result.modulate = color
	result.no_depth_test = true
	result.position = Vector3(0.0, height, 0.0)
	return result


static func _outline_points(shape: Dictionary) -> PackedVector3Array:
	var points := PackedVector3Array()
	match shape.get("kind"):
		CombatGeometry.KIND_CIRCLE:
			var center := shape["center"] as Vector3
			for index in range(SEGMENTS):
				var angle := TAU * float(index) / float(SEGMENTS)
				points.append(_lift(center + Vector3(cos(angle), 0.0, sin(angle)) * float(shape["radius"])))
		CombatGeometry.KIND_CONE:
			var origin := shape["origin"] as Vector3
			var dir := shape["dir"] as Vector3
			var half := float(shape["angle"]) * 0.5
			var steps := maxi(int(float(shape["angle"]) / 6.0), 4)
			var inner := float(shape.get("inner", 0.0))
			if inner <= 0.001:
				points.append(_lift(origin))
			else:
				for index in range(steps + 1):
					var degrees := half - 2.0 * half * float(index) / float(steps)
					points.append(_lift(origin + CombatGeometry.rotate_flat(dir, degrees) * inner))
			for index in range(steps + 1):
				var degrees := -half + 2.0 * half * float(index) / float(steps)
				points.append(_lift(origin + CombatGeometry.rotate_flat(dir, degrees) * float(shape["radius"])))
		CombatGeometry.KIND_RECT:
			var origin := shape["origin"] as Vector3
			var dir := shape["dir"] as Vector3
			var side := Vector3(-dir.z, 0.0, dir.x) * float(shape["width"]) * 0.5
			var far := origin + dir * float(shape["length"])
			points.append(_lift(origin - side))
			points.append(_lift(origin + side))
			points.append(_lift(far + side))
			points.append(_lift(far - side))
	return points


static func _lift(point: Vector3) -> Vector3:
	return Vector3(point.x, point.y + LIFT, point.z)


static func _fan_mesh(outline: PackedVector3Array) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	for point in outline:
		center += point
	center /= float(outline.size())
	for index in range(outline.size()):
		tool.add_vertex(center)
		tool.add_vertex(outline[index])
		tool.add_vertex(outline[(index + 1) % outline.size()])
	return tool.commit()


static func _ribbon_mesh(outline: PackedVector3Array, width: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(outline.size()):
		var a := outline[index] + Vector3.UP * 0.01
		var b := outline[(index + 1) % outline.size()] + Vector3.UP * 0.01
		var dir := CombatGeometry.flat(b - a)
		if dir.length() <= 0.0001:
			continue
		dir = dir.normalized()
		var side := Vector3(-dir.z, 0.0, dir.x) * width * 0.5
		_quad(tool, a - side, a + side, b + side, b - side)
	return tool.commit()


static func _quad(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tool.add_vertex(a)
	tool.add_vertex(b)
	tool.add_vertex(c)
	tool.add_vertex(a)
	tool.add_vertex(c)
	tool.add_vertex(d)

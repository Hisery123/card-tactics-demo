class_name GroundCoverBuilder
extends Node3D
## Decoration layer: scatters small ground cover (grass tufts) over terrain
## cells with a MultiMesh. Visual only: no collision, no gameplay meaning.

@export var terrain_map: TerrainMapData
## Scene whose first MeshInstance3D provides the mesh (e.g. the grass tuft GLB).
@export var cover_scene: PackedScene
@export var tokens: PackedStringArray = PackedStringArray(["G"])
@export_range(0.0, 24.0, 0.5) var instances_per_cell: float = 5.0
@export var scale_range: Vector2 = Vector2(0.9, 1.9)
## Cells at or above this height are skipped (cliff tops).
@export var maximum_cell_height: float = 0.5
@export var cover_seed: int = 5
@export var cast_shadows: bool = false


func _ready() -> void:
	rebuild.call_deferred()


func rebuild() -> void:
	for child in get_children():
		child.queue_free()
	if terrain_map == null or cover_scene == null:
		return
	var source := cover_scene.instantiate()
	var mesh_instances := source.find_children("*", "MeshInstance3D", true, false)
	var mesh: Mesh = (mesh_instances[0] as MeshInstance3D).mesh if not mesh_instances.is_empty() else null
	source.free()
	if mesh == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = cover_seed
	var transforms: Array[Transform3D] = []
	var half := terrain_map.cell_size * 0.5
	for row in range(terrain_map.get_height()):
		for column in range(terrain_map.get_width()):
			var cell := Vector2i(column, row)
			if terrain_map.get_token(cell) not in tokens or terrain_map.get_cell_height(cell) >= maximum_cell_height:
				continue
			var centre := Vector3(
				(float(column) - float(terrain_map.get_width() - 1) * 0.5) * terrain_map.cell_size,
				terrain_map.get_cell_height(cell),
				(float(row) - float(terrain_map.get_height() - 1) * 0.5) * terrain_map.cell_size
			)
			var count := int(instances_per_cell) + (1 if rng.randf() < fmod(instances_per_cell, 1.0) else 0)
			for index in range(count):
				var basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(scale_range.x, scale_range.y))
				transforms.append(Transform3D(basis, centre + Vector3(rng.randf_range(-half, half), 0.0, rng.randf_range(-half, half))))
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for index in range(transforms.size()):
		multimesh.set_instance_transform(index, transforms[index])
	var instance := MultiMeshInstance3D.new()
	instance.name = "GroundCover"
	instance.multimesh = multimesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)

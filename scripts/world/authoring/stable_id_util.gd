class_name WorldStableIdUtil
extends RefCounted


static func generate_unique_id(
	element_type: StringName,
	scene_context: StringName,
	existing_ids: Array[StringName]
) -> StringName:
	var type_part := _sanitize(str(element_type))
	var context_part := _sanitize(str(scene_context))
	var prefix := type_part if context_part.is_empty() else "%s_%s" % [context_part, type_part]
	var used: Dictionary = {}
	for existing_id in existing_ids:
		used[existing_id] = true
	var index := 1
	while true:
		var candidate := StringName("%s_%03d" % [prefix, index])
		if not used.has(candidate):
			return candidate
		index += 1
	return &""


static func _sanitize(value: String) -> String:
	var result := value.strip_edges().to_lower().replace(" ", "_").replace("-", "_")
	while "__" in result:
		result = result.replace("__", "_")
	return result.trim_prefix("_").trim_suffix("_")

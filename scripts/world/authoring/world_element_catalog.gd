class_name WorldElementCatalog
extends Resource

@export var elements: Array[WorldElementData] = []


func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	var seen_ids: Dictionary = {}
	for index in range(elements.size()):
		var element := elements[index]
		if element == null:
			errors.append("elements[%d] is null" % index)
			continue
		if element.id.is_empty():
			errors.append("elements[%d] has an empty id" % index)
		elif seen_ids.has(element.id):
			errors.append("duplicate element id: %s" % element.id)
		else:
			seen_ids[element.id] = true
		if element.display_name.strip_edges().is_empty():
			errors.append("%s has an empty display_name" % element.id)
		if element.scene == null:
			errors.append("%s has no PackedScene" % element.id)
		if element.default_parent_group.is_empty():
			errors.append("%s has no default_parent_group" % element.id)
	return errors


func get_elements_by_category(category: WorldElementData.Category) -> Array[WorldElementData]:
	var result: Array[WorldElementData] = []
	for element in elements:
		if element != null and element.category == category:
			result.append(element)
	return result

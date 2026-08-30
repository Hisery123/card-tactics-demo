class_name OreNode3D
extends Interactable3D

@export var ore_reward: int = 1


func is_available() -> bool:
	return not WorldState.has_flag(WorldState.harvested_resource_nodes, stable_id)


func interact(_actor: PartyAvatar3D) -> void:
	if not is_available():
		return
	WorldState.mark_flag(WorldState.harvested_resource_nodes, stable_id)
	WorldState.add_resource(&"ore", ore_reward)
	_refresh_availability_visual()

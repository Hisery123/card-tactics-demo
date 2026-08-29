class_name Chest3D
extends Interactable3D

@export var gold_reward: int = 25


func is_available() -> bool:
	return not WorldState.has_flag(WorldState.opened_chests, stable_id)


func interact(_actor: PartyAvatar3D) -> void:
	if not is_available():
		return
	WorldState.mark_flag(WorldState.opened_chests, stable_id)
	WorldState.add_gold(gold_reward)
	_refresh_availability_visual()

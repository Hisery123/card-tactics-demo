class_name CardSpatial3D
extends RefCounted


const CARD_UNITS_TO_WORLD: float = 0.02


static func card_distance_to_world(value: float) -> float:
	return maxf(value * CARD_UNITS_TO_WORLD, 0.0)


static func card_speed_to_world(value: float) -> float:
	return maxf(value * CARD_UNITS_TO_WORLD, 0.0)


static func card_width_to_world(value: float) -> float:
	return maxf(value * CARD_UNITS_TO_WORLD, 0.0)

class_name Enemy25D
extends CharacterBody3D


signal health_changed(current: int, maximum: int)
signal died

@export var max_health: int = 20
var current_health: int = 20


func _ready() -> void:
	current_health = max_health
	health_changed.emit(current_health, max_health)


func take_damage(amount: int) -> void:
	if amount <= 0 or is_defeated():
		return
	current_health = maxi(current_health - amount, 0)
	health_changed.emit(current_health, max_health)
	if is_defeated():
		collision_layer = 0
		collision_mask = 0
		visible = false
		died.emit()


func get_current_health() -> int:
	return current_health


func is_defeated() -> bool:
	return current_health <= 0

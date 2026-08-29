class_name Shop3D
extends Interactable3D

signal shop_requested(shop: Shop3D)

@export var service_price: int = 10


func interact(_actor: PartyAvatar3D) -> void:
	shop_requested.emit(self)

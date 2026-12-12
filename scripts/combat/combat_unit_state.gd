class_name CombatUnitState
extends RefCounted
## Per-battle runtime state of one combatant. Created by AbilitySystem and
## discarded with the battle scene, so nothing leaks into the next fight.

var unit: CombatUnit3D
var definition: CombatantDefinition
var kit: UnitKit
## Duplicated per unit so class stats never touch the shared card resources.
var move_card: CardData
var attack_card: CardData

## card_id -> last round (inclusive) in which the card is still resting.
var cooldown_until: Dictionary = {}
## Named counters (tide, charge, thread ends ...).
var resources: Dictionary = {}
## status id -> {damage, ticks, fresh, label}
var dots: Dictionary = {}
## Remaining absorb points and the round after which they vanish.
var protection: int = 0
var protection_expires_round: int = 0
## Cleared when a round starts / a beat ends.
var round_flags: Dictionary = {}
var beat_flags: Dictionary = {}
## Lives for the whole battle (stage counters, summon counts).
var battle_flags: Dictionary = {}


func get_resource(id: StringName) -> int:
	return int(resources.get(id, 0))


func set_resource(id: StringName, value: int, maximum: int = 99) -> void:
	resources[id] = clampi(value, 0, maximum)


func get_hand() -> Array[CardData]:
	var hand: Array[CardData] = []
	if move_card != null:
		hand.append(move_card)
	if attack_card != null:
		hand.append(attack_card)
	if definition != null:
		hand.append_array(definition.cards)
	return hand


func find_card(card_id: String) -> CardData:
	for card in get_hand():
		if card.card_id == card_id:
			return card
	return null

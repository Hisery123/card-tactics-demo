class_name Player25D
extends CombatUnit3D
## Player-controlled combatant. All behaviour lives in CombatUnit3D.


func _init() -> void:
	team_id = CombatantTeams3D.PLAYER
	combatant_label = "Hero"

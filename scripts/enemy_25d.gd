class_name Enemy25D
extends CombatUnit3D
## AI-controlled combatant. All behaviour lives in CombatUnit3D.


func _init() -> void:
	team_id = CombatantTeams3D.ENEMY
	combatant_label = "Enemy"

class_name CombatantStatus
extends RefCounted
## Read-only view of a combatant's temporary effects for the HUD.
## It only inspects existing public state; it never changes combat rules.

const ICON_BOUND: Texture2D = preload("res://art/ui/icons/status_bound.svg")
const ICON_SLOW: Texture2D = preload("res://art/ui/icons/status_slow.svg")


## Returns entries of {id, label, icon, tooltip} for effects currently active.
static func read(combatant: Node) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not is_instance_valid(combatant):
		return result
	var skips := int(combatant.get("skip_next_command_count")) if "skip_next_command_count" in combatant else 0
	if skips > 0:
		result.append({
			"id": &"bound",
			"label": "束缚",
			"icon": ICON_BOUND,
			"tooltip": "束缚：将跳过下一个尚未开始的行动。",
		})
	var speed := float(combatant.get("current_move_speed_multiplier")) if "current_move_speed_multiplier" in combatant else 1.0
	if speed < 0.999:
		result.append({
			"id": &"slow",
			"label": "减速",
			"icon": ICON_SLOW,
			"tooltip": "减速：本行动拍内移动速度降低 %d%%。" % roundi((1.0 - speed) * 100.0),
		})
	# Class / enemy statuses (bleed, protection, charge states ...).
	var parent := combatant.get_parent()
	var ability_system := parent.get_node_or_null("AbilitySystem") if parent != null else null
	if ability_system != null:
		for entry: Dictionary in ability_system.call("get_status_entries", combatant):
			var shown := entry.duplicate()
			shown["icon"] = ICON_BOUND
			result.append(shown)
	return result


static func is_alive(combatant: Node) -> bool:
	return is_instance_valid(combatant) and combatant.has_method("is_alive") and bool(combatant.call("is_alive"))

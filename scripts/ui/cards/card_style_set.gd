class_name CardStyleSet
extends Resource
## Maps CardData to a CardFrameStyle. New cards get a frame automatically from
## their existing data fields; no per-card UI work is needed.

@export var styles: Array[CardFrameStyle] = []
@export var fallback: CardFrameStyle


func get_style(card: CardData) -> CardFrameStyle:
	var wanted := get_archetype_id(card)
	for style in styles:
		if style != null and style.archetype_id == wanted:
			return style
	return fallback


static func get_archetype_id(card: CardData) -> StringName:
	if card == null:
		return &"skill"
	if card.effect_type == CardData.EffectType.ABILITY:
		return StringName(str(card.ability_params.get("archetype", "skill")))
	if card.control_effect != CardData.ControlEffect.NONE:
		return &"control"
	match card.effect_type:
		CardData.EffectType.TELEPORT:
			return &"blink"
		CardData.EffectType.MOVE:
			return &"move"
		CardData.EffectType.LOCKED_ATTACK:
			return &"attack"
		CardData.EffectType.PROJECTILE:
			return &"area" if card.projectile_count > 1 else &"projectile"
		CardData.EffectType.SHIELD:
			return &"defense"
		CardData.EffectType.HEAL:
			return &"support"
	return &"skill"


static func get_timing_name(card: CardData) -> String:
	match card.action_timing:
		CardData.ActionTiming.PRIMARY:
			return "主行动"
		CardData.ActionTiming.INSTANT:
			return "瞬发"
		CardData.ActionTiming.QUICK:
			return "速攻"
	return ""


static func get_timing_glyph(card: CardData) -> String:
	match card.action_timing:
		CardData.ActionTiming.PRIMARY:
			return "主"
		CardData.ActionTiming.INSTANT:
			return "瞬"
		CardData.ActionTiming.QUICK:
			return "速"
	return ""

extends SceneTree
## Generates resources/combat/**.tres from data/combat/forest_v01.json.
## Run: tools/combat/build_combat_data.sh
## The JSON table is the single place to tune numbers; never edit the .tres.

const SOURCE := "res://data/combat/forest_v01.json"
const OUT := "res://resources/combat"
const ICONS := {
	"move": "card_move", "blink": "card_flash", "projectile": "card_arcane_shot", "area": "card_volley",
	"defense": "card_shield", "control": "card_cocoon", "support": "card_skill", "skill": "card_skill",
	"attack": "card_attack",
}
const CATEGORIES := {
	"move": CardData.CardCategory.MOVEMENT, "blink": CardData.CardCategory.MOVEMENT,
	"projectile": CardData.CardCategory.ATTACK, "area": CardData.CardCategory.ATTACK,
	"attack": CardData.CardCategory.ATTACK, "defense": CardData.CardCategory.DEFENSE,
	"control": CardData.CardCategory.SKILL, "support": CardData.CardCategory.UTILITY,
	"skill": CardData.CardCategory.SKILL,
}
const VFX := {
	"arrow": [&"cast_arrow", &"arrow", &"hit_basic"],
	"magic": [&"cast_magic", &"magic_bolt", &"hit_magic"],
	"blink": [&"blink_depart", &"magic_bolt", &"blink_arrive"],
}


func _initialize() -> void:
	var table: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE))
	var definitions := {}
	var pending_links: Array = []
	for entry: Dictionary in table["units"]:
		var definition := CombatantDefinition.new()
		var id := str(entry["id"])
		definition.unit_id = StringName(id)
		definition.display_name = entry["name"]
		definition.summary = entry.get("summary", "")
		definition.is_player_class = bool(entry["player"])
		definition.max_health = int(entry["hp"])
		definition.attack_damage = int(entry["attack"])
		definition.attack_range = float(entry["attack_range"])
		definition.move_distance = float(entry["move"])
		definition.move_speed = float(entry["speed"])
		definition.kit_script = load("res://scripts/combat/kits/%s.gd" % entry["kit"])
		if entry.has("brain"):
			definition.brain_script = load("res://scripts/combat/ai/brains/%s.gd" % entry["brain"])
		definition.visual_scene = load(entry["visual"]) if ResourceLoader.exists(entry["visual"]) else null
		definition.portrait = load(entry["portrait"]) if ResourceLoader.exists(entry["portrait"]) else null
		definition.tint = Color.html(entry.get("tint", "#ffffff"))
		var passives: Array[Dictionary] = []
		passives.assign(entry.get("passives", []))
		definition.passives = passives
		var kit_params := {}
		for key: String in entry.get("kit_params", {}):
			var value: Variant = entry["kit_params"][key]
			if value is String and (value as String).begins_with("@unit:"):
				pending_links.append([definition, key, (value as String).trim_prefix("@unit:")])
			else:
				kit_params[key] = value
		definition.kit_params = kit_params
		var cards: Array[CardData] = []
		DirAccess.make_dir_recursive_absolute("%s/cards/%s" % [OUT, id])
		for card_entry: Dictionary in entry["cards"]:
			var card := _build_card(card_entry)
			var path := "%s/cards/%s/%s.tres" % [OUT, id, card.card_id]
			_save(card, path)
			cards.append(load(path))
		definition.cards = cards
		definitions[id] = definition
	DirAccess.make_dir_recursive_absolute(OUT + "/units")
	# Units referenced by others (summons) are saved first so links are external.
	var saved := {}
	for link: Array in pending_links:
		var target_id: String = link[2]
		if not saved.has(target_id):
			_save(definitions[target_id], "%s/units/%s.tres" % [OUT, target_id])
			saved[target_id] = load("%s/units/%s.tres" % [OUT, target_id])
		(link[0] as CombatantDefinition).kit_params[link[1]] = saved[target_id]
	for id: String in definitions:
		if not saved.has(id):
			_save(definitions[id], "%s/units/%s.tres" % [OUT, id])
			saved[id] = load("%s/units/%s.tres" % [OUT, id])
	DirAccess.make_dir_recursive_absolute(OUT + "/encounters")
	for entry: Dictionary in table["encounters"]:
		var encounter := EncounterDefinition.new()
		encounter.encounter_id = StringName(str(entry["id"]))
		encounter.display_name = entry["name"]
		encounter.summary = entry.get("summary", "")
		var enemies: Array[CombatantDefinition] = []
		for enemy_id: String in entry["enemies"]:
			enemies.append(saved[enemy_id])
		encounter.enemies = enemies
		_save(encounter, "%s/encounters/%s.tres" % [OUT, entry["id"]])
	var catalog := CombatCatalog.new()
	var classes: Array[CombatantDefinition] = []
	var enemy_types: Array[CombatantDefinition] = []
	for entry: Dictionary in table["units"]:
		if bool(entry["player"]):
			classes.append(saved[str(entry["id"])])
		else:
			enemy_types.append(saved[str(entry["id"])])
	catalog.version = str(table.get("version", ""))
	catalog.classes = classes
	catalog.enemies = enemy_types
	var encounters: Array[EncounterDefinition] = []
	for entry: Dictionary in table["encounters"]:
		encounters.append(load("%s/encounters/%s.tres" % [OUT, entry["id"]]))
	catalog.encounters = encounters
	_save(catalog, OUT + "/forest_catalog.tres")
	print("COMBAT DATA: units=%d cards=%d encounters=%d" % [
		definitions.size(), _card_count(definitions), encounters.size(),
	])
	quit()


func _card_count(definitions: Dictionary) -> int:
	var total := 0
	for definition: CombatantDefinition in definitions.values():
		total += definition.cards.size()
	return total


func _build_card(entry: Dictionary) -> CardData:
	var card := CardData.new()
	card.card_id = entry["id"]
	card.display_name = entry["name"]
	card.description = entry["description"]
	var archetype := str(entry.get("archetype", "skill"))
	card.icon = load("res://art/ui/icons/%s.svg" % ICONS.get(archetype, "card_skill"))
	card.category = CATEGORIES.get(archetype, CardData.CardCategory.SKILL)
	card.effect_type = CardData.EffectType.ABILITY
	card.action_timing = (
		CardData.ActionTiming.INSTANT if entry["timing"] == "instant" else CardData.ActionTiming.PRIMARY
	)
	match str(entry["target"]):
		"position":
			card.targeting_type = CardData.TargetingType.POSITION
			card.cast_target_policy = CardData.CastTargetPolicy.POSITION_CLAMPED
		"direction":
			card.targeting_type = CardData.TargetingType.DIRECTION
			card.cast_target_policy = CardData.CastTargetPolicy.DIRECTION
		_:
			card.targeting_type = CardData.TargetingType.NONE
	card.cooldown_rounds = int(entry.get("cooldown", 0))
	card.damage = int(entry.get("damage", 0))
	card.shield = int(entry.get("shield", 0))
	card.range_distance = float(entry.get("range", 0))
	card.move_distance = float(entry.get("move", 0))
	card.projectile_speed = float(entry.get("speed", 0))
	card.projectile_width = float(entry.get("width", 0))
	var params: Dictionary = (entry.get("params", {}) as Dictionary).duplicate(true)
	params["archetype"] = archetype
	card.ability_params = params
	var vfx: Array = VFX.get(str(entry.get("vfx", "arrow")), VFX["arrow"])
	card.cast_vfx = vfx[0] if archetype != "move" else &""
	card.projectile_vfx = vfx[1]
	card.impact_vfx = vfx[2]
	if archetype == "attack":
		card.cast_vfx = &"slash_basic"
		card.impact_vfx = &"hit_heavy"
	return card


func _save(resource: Resource, path: String) -> void:
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		push_error("Cannot save %s (%d)" % [path, error])

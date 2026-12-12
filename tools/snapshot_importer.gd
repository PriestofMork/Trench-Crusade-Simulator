class_name SnapshotImporter
extends RefCounted
## Turns the Trench Companion data snapshot into our data files for one
## faction (brief 013, rulings 1 to 4): its units (not mercenaries), the items
## of its armoury (not exploration-only items nor "special" ones), and a
## faction file with costs, limits and per-faction restrictions. The output
## goes into a private folder only (res://data/private/ in the game; a test
## folder in tests): never into public data.
##
## Everything the snapshot names (keywords, abilities, item properties) maps
## to our registry names through the one mapping table below. What has no
## match is still imported, marked not implemented (NotImplemented), and
## listed in the import report. The snapshot's own ids never reach our data:
## files are named after the entry's name ("Pistol / Revolver" ->
## pistol_revolver).
##
## Run it with tools/import_snapshot.gd. This class never touches the scene
## tree; it reads JSON files and writes JSON files.

# --- The mapping table --------------------------------------------------------

## Snapshot keyword id -> our keyword id. Model keywords (LEADER, COVER) on
## an item are tags of the item too (they go to its model). Missing: not
## implemented.
const KEYWORDS: Dictionary[String, String] = {
	"kw_armourpiercing": "armour_piercing", "kw_assault": "assault", "kw_automatic": "automatic",
	"kw_bayonetlug": "bayonet_lug", "kw_block": "block", "kw_cleave": "cleave", "kw_consumable": "consumable",
	"kw_cover": "cover", "kw_critical": "critical", "kw_cumbersome": "cumbersome", "kw_deadly": "deadly",
	"kw_fire": "fire", "kw_flamethrower": "flamethrower", "kw_gas": "gas", "kw_grenade": "grenade",
	"kw_heavy": "heavy", "kw_held": "held", "kw_ignorearmour": "ignore_armour", "kw_pistol": "pistol",
	"kw_reload": "reload", "kw_riskyaction": "risky", "kw_scatter": "scatter", "kw_shieldcombo": "shield_combo",
	"kw_shotgun": "shotgun", "kw_shrapnel": "shrapnel",
	"kw_blessed": "blessed", "kw_demonic": "demonic", "kw_fear": "fear", "kw_golem": "golem",
	"kw_infiltrator": "infiltrator", "kw_leader": "leader", "kw_regenerate": "regenerate",
	"kw_skirmisher": "skirmisher", "kw_strong": "strong", "kw_tough": "tough",
	# Brief 023.
	"kw_mined": "mined", "kw_deployable": "deployable",
	# Brief 024.
	"kw_artificial": "artificial", "kw_difficultterrain": "difficult_terrain",
}
## Snapshot keyword id -> rank keyword (the unit's "rank").
const RANKS: Dictionary[String, String] = {"kw_elite": "ELITE"}
## Snapshot ability id -> our ability id. Missing: not implemented.
const ABILITIES: Dictionary[String, String] = {
	"ab_aim": "aim", "ab_absolutefaith": "absolute_faith", "ab_onwardschristiansoldiers": "onward_christian_soldiers",
	"ab_godiswithus": "god_is_with_us", "ab_shockcharge": "shock_charge", "ab_assaultdrill": "assault_drill",
	"ab_finishthefallen": "finish_the_fallen", "ab_expertmedic": "expert_medic", "ab_treat": "treat",
	"ab_mountaineer": "ropes_and_pitons", "ab_fanfare": "fanfare", "ab_inuredtopain": "inured_to_pain",
	"ab_bullseye": "bulls_eye", "ab_liquidfire": "liquid_fire", "ab_tungstenorichalcumalloyshot": "alloy_shot",
	"ab_focusedfire": "focused_fire", "ab_quickbursts": "quick_bursts", "ab_steadfast": "steadfast", "ab_bulky": "bulky",
	# Brief 023.
	"ab_shovel": "dug_in", "ab_binoculars": "survey_the_land", "ab_shrine": "site_of_worship", "ab_tearitdown": "tear_it_down",
	"ab_holdyourfire": "hold_your_fire", "ab_trenchmole": "trench_mole", "ab_battlefielddemolition": "battlefield_demolition",
	"ab_fortifyeng": "fortify", "ab_demineengineer": "defuse_mine", "ab_setmineengineer": "set_mine",
	"ab_ballisticboxarmour": "ballistic_box_armour", "ab_despatch": "despatch",
	# Brief 024 (Heretic Legion).
	"ab_puppetmaster": "puppet_master", "ab_hide": "hide", "ab_stealthgenerator": "stealth_generator",
	"ab_unholyhymns": "unholy_hymns", "ab_hereticlegionnaire": "heretic_legionnaire", "ab_lopingdash": "loping_dash",
	"ab_assaultbeast": "assault_beast", "ab_levitate": "levitate", "ab_abioticlife": "abiotic_life",
	"ab_artillerywitchbattery": "artillery_witch_battery", "ab_duck": "duck", "ab_infernalstrike": "infernal_strike",
	"ab_mightyexplosion": "mighty_explosion", "ab_lawofhell": "law_of_hell", "ab_darkblessing": "dark_blessing",
	"ab_gunsilent": "silent", "ab_pairedweapon": "harrowing_assault", "ab_evilpower": "evil_power",
	"ab_talisman": "talisman", "ab_contract": "fiery_exodus",
}
## Snapshot upgrade id -> our ability that implements it in the warband
## builder (brief 023: the Yeoman's INFILTRATOR upgrade is the Trench Mole).
const UPGRADES: Dictionary[String, String] = {
	"up_infiltrator": "trench_mole",
	# Brief 024: the Heretic Trooper's Legionnaire upgrade.
	"up_heretictrooper_hereticlegionnaire": "heretic_legionnaire",
}
## Snapshot ability id -> an item property it stands for (brief 014): the
## Satchel Charge's Heavy Explosive is USES PER GAME(1).
const ABILITY_PROPERTIES: Dictionary[String, Dictionary] = {"ab_heavyexplosive": {"uses_per_game": 1}}
## Item property keys (an item's "contextdata") that change nothing for us:
## bookkeeping of the snapshot's own app, or what an ability already covers
## (ignore_armour: the Misericordia's Despatch, IGNORE ARMOUR only against Down).
const IGNORED_PROPERTIES: Array[String] = [
	"get_weapon", "off_hand_functional", "ignore_count", "warband_wide", "validate_final_unit_equipment",
	"model_equipment_restriction", "add_stat_option", "bonus_ability", "stationary", "activated", "eq_limit",
	"ignore_armour", "option_search_viable",
]
## What ignore_mod names -> our keyword.
const IGNORE_MODIFIERS: Dictionary[String, String] = {
	"cover": "ignore_cover", "long_range": "ignore_long_range", "armour": "ignore_armour",
	# Brief 024 (the Infernal Bomb).
	"elevated_position": "ignore_elevated",
}
## Item properties that stand for an ability of ours (brief 024: the
## Blasphemous Staff's choice of a bonus is Evil Power).
const PROPERTY_ABILITIES: Dictionary[String, String] = {"choose_bonus_ability": "evil_power"}
## Snapshot keyword ids named only in an ammunition's "antikeyword" check
## whose keyword of ours takes a value (BLAST(X)), so they are not in KEYWORDS.
const CHECK_KEYWORDS: Dictionary[String, String] = {"kw_blast": "blast"}
## Snapshot abilities that only matter in a campaign: reported apart, not as
## missing (brief 024: Chattel).
const CAMPAIGN_ONLY: Array[String] = ["ab_chattel"]
## Snapshot categories we import (others, such as "special", are left out).
const CATEGORIES: Array[String] = ["ranged", "melee", "grenade", "armour", "shield", "equipment"]
## Snapshot movetype -> our movement type.
const MOVE_TYPES: Dictionary[int, String] = {0: "infantry"}

# --- The run ------------------------------------------------------------------

## What one run found and did.
class Report:
	extends RefCounted
	var faction_name: String = ""
	var units: PackedStringArray = PackedStringArray()
	var items: PackedStringArray = PackedStringArray()
	## "Unit or item: NAME (snapshot id)" per thing not implemented.
	var not_implemented_abilities: PackedStringArray = PackedStringArray()
	var not_implemented_keywords: PackedStringArray = PackedStringArray()
	## Abilities that are campaign rules only (brief 024: Chattel).
	var campaign_only: PackedStringArray = PackedStringArray()
	## Properties of items with no mapping (neither mapped nor ignored).
	var unknown_properties: PackedStringArray = PackedStringArray()
	## Snapshot restrictions with no rule kind yet (LoadoutRule).
	var unmapped_restrictions: PackedStringArray = PackedStringArray()
	var skipped: PackedStringArray = PackedStringArray()
	var errors: PackedStringArray = PackedStringArray()

	func text() -> String:
		var lines: PackedStringArray = PackedStringArray()
		lines.append("Import report: %s" % faction_name)
		lines.append("Units (%d): %s" % [units.size(), ", ".join(units)])
		lines.append("Items (%d): %s" % [items.size(), ", ".join(items)])
		for pair: Array in [
			["Abilities not implemented", not_implemented_abilities], ["Keywords not implemented", not_implemented_keywords],
			["Campaign only (no effect in a single game)", campaign_only],
			["Item properties with no mapping", unknown_properties],
			["Restrictions with no rule kind", unmapped_restrictions], ["Left out", skipped], ["Errors", errors],
		]:
			var list: PackedStringArray = pair[1]
			lines.append("%s (%d):" % [pair[0], list.size()])
			for entry: String in list:
				lines.append("  - %s" % entry)
		return "\n".join(lines)


var _snapshot: String
var _report: Report = Report.new()
var _models: Dictionary = {}
var _abilities: Dictionary = {}
var _equipment: Dictionary = {}
var _keywords: Dictionary = {}
var _upgrades: Dictionary = {}
## Snapshot item id -> our item id, for the items imported.
var _item_ids: Dictionary[String, String] = {}


## Whether `out_dir` is a folder the importer may write to: not inside the
## project's public data (res://data/ outside res://data/private/), nor
## anywhere else in the project but tests' own output (user:// is fine).
static func output_error(out_dir: String) -> String:
	var path: String = out_dir.simplify_path()
	if path.begins_with("res://"):
		if path == "res://data/private" or path.begins_with("res://data/private/"):
			return ""
		return "The importer writes only into res://data/private/ (gitignored), not %s." % out_dir
	if path.begins_with("user://"):
		return ""
	var project: String = ProjectSettings.globalize_path("res://").simplify_path()
	if path.begins_with(project):
		return output_error("res://" + path.substr(project.length()).trim_prefix("/"))
	return ""


## Reads the snapshot in `snapshot_dir` (the folder holding units/,
## collectable/, ...) and writes faction `faction_id`'s files into
## `out_dir`/units, /items and /factions. Returns the report (its errors say
## what went wrong; nothing is written if the output folder is refused).
func run(snapshot_dir: String, faction_id: String, out_dir: String) -> Report:
	_snapshot = snapshot_dir
	var refused: String = output_error(out_dir)
	if refused != "":
		_report.errors.append(refused)
		return _report
	_models = _by_id("units/model.json")
	_abilities = _by_id("units/ability.json")
	_equipment = _by_id("collectable/equipment.json")
	_keywords = _by_id("general/keyword.json")
	_upgrades = _by_id("units/upgrade.json")
	var factions: Dictionary = _by_id("faction/faction.json")
	if not factions.has(faction_id):
		_report.errors.append("No faction '%s' in the snapshot." % faction_id)
		return _report
	var faction: Dictionary = factions[faction_id]
	_report.faction_name = String(faction.get("name", faction_id))
	var faction_file: Dictionary = {"name": _report.faction_name, "units": {}, "items": {}}
	var faction_keyword: String = String((faction.get("contextdata", {}) as Dictionary).get("faction_keyword", {}).get("name", ""))
	if faction_keyword != "":
		faction_file["keyword"] = _keyword_name(faction_keyword)
	# Brief 023: the Fireteams a faction rule allows.
	var rules: Dictionary = _by_id("faction/rule.json")
	for rule_id: Variant in faction.get("rules", []):
		var fireteams: Variant = (rules.get(String(rule_id), {}).get("contextdata", {}) as Dictionary).get("add_fireteam_warband", null)
		if fireteams is Dictionary:
			faction_file["fireteams"] = int((fireteams as Dictionary).get("count", 0))

	# The armoury first: units refer to its items.
	for relation: Dictionary in _list("relationships/factionequipmentrelationship.json"):
		if not (relation.get("faction_id", []) as Array).has(faction_id):
			continue
		var eq_id: String = String(relation.get("equipment_id", ""))
		var item: Dictionary = _equipment.get(eq_id, {})
		if item.is_empty():
			_report.errors.append("Armoury entry %s names an unknown item %s." % [relation.get("id"), eq_id])
			continue
		if (relation.get("tags", {}) as Dictionary).get("exploration_only", false):
			_report.skipped.append("%s: exploration only" % item.get("name", eq_id))
			continue
		if not _importable(item):
			_report.skipped.append("%s: category %s" % [item.get("name", eq_id), item.get("category")])
			continue
		var our_id: String = _import_item(item, out_dir)
		if our_id == "":
			continue
		var entry: Dictionary = {"cost": relation.get("cost", null), "cost_type": "glory" if int(relation.get("costtype", 0)) == 1 else "ducats"}
		var restrictions: Array = _restrictions(relation, String(item.get("name", eq_id)))
		if int(relation.get("limit", 0)) > 0:
			restrictions.append({"rule": "warband_limit", "count": int(relation["limit"])})
		if not restrictions.is_empty():
			entry["restrictions"] = restrictions
		faction_file["items"][our_id] = entry

	# The units (not mercenaries), with their fixed kit.
	var kits: Array = _list("relationships/modelequipmentrelationship.json")
	var upgrade_relations: Array = _list("relationships/modelupgraderelationship.json")
	for relation: Dictionary in _list("relationships/factionmodelrelationship.json"):
		if not (relation.get("faction_id", []) as Array).has(faction_id):
			continue
		var model_id: String = String(relation.get("model_id", ""))
		var model: Dictionary = _models.get(model_id, {})
		if model.is_empty():
			_report.errors.append("Roster entry %s names an unknown model %s." % [relation.get("id"), model_id])
			continue
		if relation.get("mercenary", false):
			_report.skipped.append("%s: mercenary" % model.get("name", model_id))
			continue
		var unit_entry: Dictionary = {"cost": relation.get("cost", null), "min": int(relation.get("warband_minimum", 0))}
		if int(relation.get("warband_maximum", -1)) >= 0:
			unit_entry["max"] = int(relation["warband_maximum"])
		var unit_id: String = _import_unit(model, relation, kits, upgrade_relations, out_dir, unit_entry)
		if unit_id != "":
			faction_file["units"][unit_id] = unit_entry
	var name: String = _snake(String((faction.get("tags", {}) as Dictionary).get("url_custom", _report.faction_name)))
	_write(out_dir.path_join("factions").path_join(name + ".json"), faction_file)
	return _report


# --- Items --------------------------------------------------------------------


func _importable(item: Dictionary) -> bool:
	return CATEGORIES.has(String(item.get("category", "")))


## Writes one item; returns its id (or "" on an error, reported).
func _import_item(item: Dictionary, out_dir: String) -> String:
	var eq_id: String = String(item["id"])
	if _item_ids.has(eq_id):
		return _item_ids[eq_id]
	var our_id: String = _snake(String(item.get("name", eq_id)))
	var name: String = String(item.get("name", eq_id))
	var category: String = String(item.get("category"))
	var stats: Dictionary = item.get("stats", {})
	# The old fields first, turned into tags below (_item_tags()).
	var data: Dictionary = {"category": category}
	var keywords: Array = []
	var model_keywords: Array = []
	var negated: Array = []
	var not_implemented: Array = []
	var extra_abilities: Array = []
	var weapon: bool = category == "ranged" or category == "melee" or category == "grenade"
	if category == "ranged" or category == "melee":
		data["hands"] = int(stats.get("hands_ranged" if category == "ranged" else "hands_melee", 1))
		data["hands"] = clampi(int(data["hands"]), 1, 2)
	if category == "ranged" or category == "grenade":
		data["range"] = item.get("distance", 0)
	if category == "armour" or category == "shield":
		data["armour"] = 0
	for kw: Variant in item.get("keywords", []):
		_add_keyword(String(kw), null, name, keywords, model_keywords, not_implemented)
	var properties: Dictionary = item.get("contextdata", {})
	for key: String in properties:
		var value: Variant = properties[key]
		match key:
			"plus_dice":
				_add_signed(keywords, "dice", _first(value, "val"))
			"minus_dice":
				_add_signed(keywords, "dice", -_first(value, "val"))
			"injury_dice_mod":
				_add_signed(keywords, "injury_dice", _first(value, "modifiers"))
			"injury_flat_mod":
				# On armour and shields it is their Armour (upgrade_stat gives it too).
				if weapon:
					_add_signed(keywords, "injury_modifier", _first(value, "modifiers"))
			"automatic_mod":
				_add_value(keywords, "automatic", _first(value, "val"))
			"blast_mod":
				_add_value(keywords, "blast", _first(value, "modifiers"))
			"ignore_mod":
				for what: Variant in (value as Dictionary).get("modifiers", []):
					if IGNORE_MODIFIERS.has(String(what)):
						_add_value(keywords, IGNORE_MODIFIERS[String(what)], true)
					else:
						_report.unknown_properties.append("%s: ignore_mod %s" % [name, what])
			"extra_attack":
				data["shoot_actions"] = 1 + int((value as Dictionary).get("value", 1))
			"cleave_mod":
				# Brief 024: the Tartarus Claws' cleave value is CLEAVE(X).
				_add_value(keywords, "cleave", _first(value, "modifiers"))
			"ammunition_keyword_add":
				# Brief 024: Incendiary Ammunition gives its weapon these keywords.
				var added: Array = []
				for kw: Variant in (value as Dictionary).get("value", []):
					added.append(_check_keyword(String(kw), name))
				keywords.append({"ammunition": added})
			"equipment_add_to":
				# Brief 024: what a weapon must not have to take the ammunition.
				var refused: Array = []
				for check: Variant in (value as Dictionary).get("equip_check", []):
					if String((check as Dictionary).get("check_type", "")) != "antikeyword":
						_report.unknown_properties.append("%s: equipment_add_to %s" % [name, check.get("check_type")])
						continue
					for kw: Variant in (check as Dictionary).get("value", []):
						refused.append(_check_keyword(String(kw), name))
				if not refused.is_empty():
					keywords.append({"ammunition_not": refused})
			"keyword_add":
				for kw: Variant in (value as Dictionary).get("value", []):
					_add_keyword(String(kw), null, name, keywords, model_keywords, not_implemented)
			"keyword_ignore", "ignore_element":
				for kw: Variant in (value as Dictionary).get("value", (value as Dictionary).get("element", [])):
					_add_negated(String(kw), name, negated, not_implemented)
			"upgrade_stat":
				for upgrade: Variant in (value as Dictionary).get("upgrades", []):
					if String(upgrade.get("stat", "")) == "armour":
						data["armour"] = absi(int(upgrade.get("value", 0)))
			_:
				if PROPERTY_ABILITIES.has(key):
					# What the item's ability already is (Evil Power): added if not listed.
					var ability_id: String = _ability_of(PROPERTY_ABILITIES[key])
					if not (item.get("abilities", []) as Array).has(ability_id):
						_add_ability(ability_id, name, extra_abilities, not_implemented)
				elif not IGNORED_PROPERTIES.has(key):
					_report.unknown_properties.append("%s: %s" % [name, key])
	if category == "shield" and not _has_keyword(keywords, "held"):
		# A shield takes one hand of each (HELD, ruling 4 of brief 011).
		keywords.append("held")
	if not negated.is_empty():
		model_keywords.append({"negate": negated})
	var abilities: Array = extra_abilities
	for ab: Variant in item.get("abilities", []):
		if ABILITY_PROPERTIES.has(String(ab)):
			data.merge(ABILITY_PROPERTIES[String(ab)], true)
			continue
		_add_ability(String(ab), name, abilities, not_implemented)
	var tags: Array = _item_tags(data, _deduped(keywords) + _deduped(model_keywords), abilities)
	var out: Dictionary = {"name": name, "tags": tags}
	# Checked and written in the order of the model panel (Weapon.tag_texts()).
	var errors: PackedStringArray = PackedStringArray()
	var check: Weapon = Weapon.parse(StringName(our_id), out, name, errors)
	if check != null:
		out["tags"] = Array(check.tag_texts())
	else:
		_report.errors.append_array(errors)
	if not not_implemented.is_empty():
		out["not_implemented"] = not_implemented
	out["cost"] = null
	data = out
	_write(out_dir.path_join("items").path_join(our_id + ".json"), data)
	_item_ids[eq_id] = our_id
	_report.items.append(name)
	return our_id


## Per-faction restrictions of an armoury entry, as LoadoutRule data: who
## may take it (model_keyword) and what it needs (needs_item,
## needs_item_keyword). What has no rule kind yet is reported.
func _restrictions(relation: Dictionary, item_name: String) -> Array:
	var who: Dictionary = {}
	var result: Array = []
	var context: Dictionary = relation.get("contextdata", {})
	for key: String in context:
		if key != "faction_eq_restriction":
			_report.unmapped_restrictions.append("%s: %s" % [item_name, key])
	var restriction: Dictionary = context.get("faction_eq_restriction", {})
	for kind: String in restriction:
		for rule: Variant in restriction[kind]:
			var value: String = String(rule.get("value", ""))
			var res_type: String = String(rule.get("res_type", ""))
			if kind != "permitted":
				_report.unmapped_restrictions.append("%s: %s %s %s" % [item_name, kind, res_type, value])
				continue
			match res_type:
				"keyword":
					_append_to(who, "keywords", RANKS.get(value, _keyword_name(value)))
				"id":
					var model: Dictionary = _models.get(value, {})
					_append_to(who, "units", _snake(String(model.get("name", value))))
				"equipment":
					var item: Dictionary = _equipment.get(value, {})
					result.append({"rule": "needs_item", "items": [_snake(String(item.get("name", value)))]})
				"equipment_keyword":
					result.append({"rule": "needs_item_keyword", "keyword": KEYWORDS.get(value, value)})
				_:
					_report.unmapped_restrictions.append("%s: permitted %s %s" % [item_name, res_type, value])
	if not who.is_empty():
		who["rule"] = "model_keyword"
		result.insert(0, who)
	return result


# --- Units --------------------------------------------------------------------


func _import_unit(
	model: Dictionary, relation: Dictionary, kits: Array, upgrade_relations: Array, out_dir: String, unit_entry: Dictionary
) -> String:
	var md_id: String = String(model["id"])
	var name: String = String(model.get("name", md_id))
	var our_id: String = _snake(name)
	var stats: Dictionary = model.get("stats", {})
	var data: Dictionary = {
		"name": name, "base": int((stats.get("base", [25]) as Array)[0]), "movement": stats.get("movement", 6),
		"movement_type": MOVE_TYPES.get(int(stats.get("movetype", 0)), "infantry"),
		"ranged": int(stats.get("ranged", 0)), "melee": int(stats.get("melee", 0)), "armour": absi(int(stats.get("armour", 0))),
	}
	var factions: Array = []
	var rank: String = ""
	var keywords: Array = []
	var model_keywords: Array = []
	var negated: Array = []
	var not_implemented: Array = []
	for kw: Variant in model.get("keywords", []):
		var id: String = String(kw)
		var info: Dictionary = _keywords.get(id, {})
		if String((info.get("tags", {}) as Dictionary).get("category", "")) == "faction":
			factions.append(_keyword_name(id))
		elif RANKS.has(id):
			rank = RANKS[id]
		else:
			_add_keyword(id, null, name, keywords, model_keywords, not_implemented)
	for key: String in model.get("contextdata", {}):
		var value: Variant = model["contextdata"][key]
		if key == "keyword_ignore":
			for kw: Variant in (value as Dictionary).get("value", []):
				_add_negated(String(kw), name, negated, not_implemented)
		elif not IGNORED_PROPERTIES.has(key):
			_report.unknown_properties.append("%s: %s" % [name, key])
	# A unit has only model keywords: any item keyword listed on it is reported.
	for entry: Variant in keywords:
		_report.unknown_properties.append("%s: item keyword %s on a model" % [name, entry])
	if not negated.is_empty():
		model_keywords.append({"negate": negated})
	var abilities: Array = []
	for ab: Variant in model.get("abilities", []):
		_add_ability(String(ab), name, abilities, not_implemented)
	var tags: Array = factions.duplicate()
	if rank != "":
		tags.append(rank)
	for entry: Variant in _deduped(model_keywords):
		tags.append(_keyword_tag(entry))
	for id: Variant in abilities:
		tags.append(AbilityRegistry.standard().get_ability(StringName(String(id))).label)
	var check: Unit = Unit.new()
	var errors: PackedStringArray = PackedStringArray()
	if check.read_tags(tags, name, errors):
		tags = Array(check.tag_texts())
	else:
		_report.errors.append_array(errors)
	data["tags"] = tags

	# Fixed kit (ruling 4): mandatory items it cannot lose. One that an
	# upgrade of this model swaps for another becomes a kit choice.
	var pre_equipped: Array = []
	var kit_options: Array = []
	var discounts: Dictionary = {}
	for kit: Dictionary in kits:
		if not (kit.get("model_id", []) as Array).has(md_id):
			continue
		var items: Array = []
		for eq: Variant in kit.get("mandatory_equipment", []):
			var item: Dictionary = _equipment.get(String(eq), {})
			if item.is_empty() or not _importable(item):
				_report.errors.append("%s: kit item %s unknown or not importable." % [name, eq])
				continue
			items.append(_import_item(item, out_dir))
		if not kit.get("removable", true):
			var swapped: Array = _kit_swaps(md_id, String(kit["id"]), kits, upgrade_relations, out_dir)
			if swapped.is_empty():
				pre_equipped.append_array(items)
			else:
				kit_options.append({"items": items, "cost": 0})
				kit_options.append_array(swapped)
		else:
			# A removable mandatory item is one it may buy at a lower cost (the Yeoman's rifle).
			for id: Variant in items:
				discounts[id] = kit.get("salevalue", null)
	data["pre_equipped"] = pre_equipped
	if not kit_options.is_empty():
		data["kit_options"] = kit_options
	# Fixed armour fills the one armour slot ("any battlekit except Armour"
	# needs no rule of its own). The snapshot gives no other unit rules.
	data["equipment_rules"] = []
	if not discounts.is_empty():
		unit_entry["item_costs"] = discounts
	# Upgrades other than kit swaps are warband building (not implemented).
	for upgrade: Dictionary in upgrade_relations:
		if not (upgrade.get("model_id_set", []) as Array).has(md_id):
			continue
		var up: Dictionary = _upgrades.get(String(upgrade.get("upgrade_id", "")), {})
		if UPGRADES.has(String(upgrade.get("upgrade_id", ""))) and abilities.has(UPGRADES[String(upgrade["upgrade_id"])]):
			continue
		if not (up.get("contextdata", {}) as Dictionary).has("change_model_equipment"):
			_report.not_implemented_abilities.append("%s: upgrade %s (warband building)" % [name, up.get("name", upgrade.get("upgrade_id"))])
	if not not_implemented.is_empty():
		data["not_implemented"] = not_implemented
	data["cost"] = relation.get("cost", null)
	data["limit"] = unit_entry.get("max", null)
	data["restrictions"] = []
	_write(out_dir.path_join("units").path_join(our_id + ".json"), data)
	_report.units.append(name)
	return our_id


## Kit options an upgrade of model `md_id` gives in place of kit `kit_id`:
## [{"items", "cost"}], empty if none.
func _kit_swaps(md_id: String, kit_id: String, kits: Array, upgrade_relations: Array, out_dir: String) -> Array:
	var result: Array = []
	for relation: Dictionary in upgrade_relations:
		if not (relation.get("model_id_set", []) as Array).has(md_id):
			continue
		var upgrade: Dictionary = _upgrades.get(String(relation.get("upgrade_id", "")), {})
		var change: Dictionary = (upgrade.get("contextdata", {}) as Dictionary).get("change_model_equipment", {})
		if not (change.get("removed", []) as Array).has(kit_id):
			continue
		var items: Array = []
		for added: Variant in change.get("added", []):
			for kit: Dictionary in kits:
				if String(kit["id"]) == String(added):
					for eq: Variant in kit.get("mandatory_equipment", []):
						var item: Dictionary = _equipment.get(String(eq), {})
						if not item.is_empty() and _importable(item):
							items.append(_import_item(item, out_dir))
		if not items.is_empty():
			result.append({"items": items, "cost": relation.get("cost", 0)})
	return result


# --- Keywords and abilities ---------------------------------------------------


## Adds snapshot keyword `kw` (with `value`) to the item keywords or model
## keywords by where ours may be listed, or to the not-implemented list.
func _add_keyword(kw: String, value: Variant, owner: String, keywords: Array, model_keywords: Array, not_implemented: Array) -> void:
	if not KEYWORDS.has(kw):
		_not_implemented(not_implemented, "keyword", _snake(_keyword_name(kw)), _keyword_name(kw), _description(kw), owner, kw)
		return
	var ours: String = KEYWORDS[kw]
	var keyword: Keyword = KeywordRegistry.standard().get_keyword(StringName(ours))
	var entry: Variant = ours if value == null else {ours: value}
	if keyword != null and keyword.holder == Keyword.Holder.MODEL:
		model_keywords.append(entry)
	else:
		keywords.append(entry)


func _add_negated(kw: String, owner: String, negated: Array, not_implemented: Array) -> void:
	if KEYWORDS.has(kw):
		if not negated.has(KEYWORDS[kw]):
			negated.append(KEYWORDS[kw])
		return
	_not_implemented(not_implemented, "keyword", "negate_" + _snake(_keyword_name(kw)), "NEGATE %s" % _keyword_name(kw),
		"Ignores the %s keyword." % _keyword_name(kw), owner, kw)


func _add_ability(ab: String, owner: String, abilities: Array, not_implemented: Array) -> void:
	var info: Dictionary = _abilities.get(ab, {})
	if ABILITIES.has(ab):
		abilities.append(ABILITIES[ab])
		return
	var label: String = String(info.get("name", ab))
	_not_implemented(not_implemented, "ability", _snake(label), label, _flatten(info.get("description", [])), owner, ab)


func _not_implemented(list: Array, kind: String, id: String, label: String, text: String, owner: String, snapshot_id: String) -> void:
	for entry: Dictionary in list:
		if entry["name"] == label:
			return
	list.append({"kind": kind, "id": id, "name": label, "text": text})
	var line: String = "%s: %s (%s)" % [owner, label, snapshot_id]
	if CAMPAIGN_ONLY.has(snapshot_id):
		_report.campaign_only.append(line)
	elif kind == "keyword":
		_report.not_implemented_keywords.append(line)
	else:
		_report.not_implemented_abilities.append(line)


## Our keyword id for snapshot keyword `kw` as named in an item check (the
## keywords an ammunition adds or refuses), or the snapshot's own name,
## reported, if we have none.
func _check_keyword(kw: String, owner: String) -> String:
	if KEYWORDS.has(kw):
		return KEYWORDS[kw]
	if CHECK_KEYWORDS.has(kw):
		return CHECK_KEYWORDS[kw]
	_report.unknown_properties.append("%s: keyword %s in an item check" % [owner, kw])
	return _snake(_keyword_name(kw))


## The snapshot ability id that maps to our ability `ours`, or "".
static func _ability_of(ours: String) -> String:
	for key: String in ABILITIES:
		if ABILITIES[key] == ours:
			return key
	return ""


func _keyword_name(kw: String) -> String:
	return String((_keywords.get(kw, {}) as Dictionary).get("name", kw.trim_prefix("kw_").to_upper()))


func _description(kw: String) -> String:
	return _flatten((_keywords.get(kw, {}) as Dictionary).get("description", []))


## The plain text of a snapshot description (nested paragraphs and lists).
static func _flatten(description: Variant) -> String:
	var parts: PackedStringArray = PackedStringArray()
	if description is Array:
		for paragraph: Variant in description:
			if paragraph is Dictionary:
				var content: String = String(paragraph.get("content", "")).strip_edges()
				if content != "":
					parts.append(content)
				var sub: String = _flatten(paragraph.get("subcontent", []))
				if sub != "":
					parts.append(sub)
	return " ".join(parts)


# --- Helpers ------------------------------------------------------------------


## The tags of an item from its fields (`data`: category, hands, range,
## armour, shoot_actions, uses_per_game), its keywords and model keywords (our ids, with
## values as {id: value}) and abilities (our ids).
static func _item_tags(data: Dictionary, keywords: Array, abilities: Array) -> Array:
	var tags: TagRegistry = TagRegistry.standard()
	var result: Array = []
	var category: String = String(data["category"])
	match category:
		"melee":
			result.append(tags.property(&"melee").text())
		"ranged", "grenade":
			result.append(tags.property(&"ranged").text(data.get("range", 0)))
			if category == "grenade" and not _has_keyword(keywords, "grenade"):
				# A grenade is GRENADE with RANGED(X) (brief 013b).
				result.append(KeywordRegistry.label_of(&"grenade").to_upper())
		"shield":
			result.append(tags.property(&"shield").text())
		"equipment":
			result.append(tags.property(&"equipment").text())
	if (category == "armour" or category == "shield") and (category == "armour" or int(data.get("armour", 0)) > 0):
		result.append(tags.property(&"armour").text(data.get("armour", 0)))
	if data.has("hands"):
		result.append(tags.property(&"one_handed" if int(data["hands"]) == 1 else &"two_handed").text())
	if int(data.get("shoot_actions", 1)) > 1:
		result.append(tags.property(&"shoot_actions").text(data["shoot_actions"]))
	if int(data.get("uses_per_game", 0)) > 0:
		result.append(tags.property(&"uses_per_game").text(data["uses_per_game"]))
	for entry: Variant in keywords:
		result.append(_keyword_tag(entry))
	for id: Variant in abilities:
		result.append(AbilityRegistry.standard().get_ability(StringName(String(id))).label)
	return result


## A keyword entry of the import ("heavy", {"automatic": 2}, {"negate":
## ["gas"]}) as its tag ("HEAVY", "AUTOMATIC(2)", "NEGATE(GAS)").
static func _keyword_tag(entry: Variant) -> String:
	var id: String = String(entry) if entry is String else String((entry as Dictionary).keys()[0])
	var value: Variant = null if entry is String else (entry as Dictionary)[id]
	var keyword: Keyword = KeywordRegistry.standard().get_keyword(StringName(id))
	if keyword == null:
		return id.to_upper()
	return keyword.tag_text(value)


static func _add_signed(keywords: Array, id: String, value: int) -> void:
	if value != 0:
		keywords.append({id: value})


static func _add_value(keywords: Array, id: String, value: Variant) -> void:
	keywords.append(id if value is bool else {id: value})


static func _has_keyword(keywords: Array, id: String) -> bool:
	for entry: Variant in keywords:
		if (entry is String and entry == id) or (entry is Dictionary and (entry as Dictionary).has(id)):
			return true
	return false


## Without repeats (the same keyword listed and given by a property).
static func _deduped(keywords: Array) -> Array:
	var seen: Array[String] = []
	var result: Array = []
	for entry: Variant in keywords:
		var key: String = String(entry) if entry is String else String((entry as Dictionary).keys()[0])
		if seen.has(key):
			continue
		seen.append(key)
		result.append(entry)
	return result


static func _first(value: Variant, key: String) -> int:
	var list: Variant = (value as Dictionary).get(key, [0]) if value is Dictionary else [0]
	return int(list[0]) if list is Array and not (list as Array).is_empty() else int(list)


static func _append_to(dict: Dictionary, key: String, value: String) -> void:
	if not dict.has(key):
		dict[key] = []
	if not (dict[key] as Array).has(value):
		dict[key].append(value)


## "Pistol / Revolver" -> "pistol_revolver"; "new-antioch" -> "new_antioch".
static func _snake(text: String) -> String:
	var out: String = ""
	for c: String in text.to_lower():
		out += c if (c >= "a" and c <= "z") or (c >= "0" and c <= "9") else "_"
	while out.contains("__"):
		out = out.replace("__", "_")
	return out.strip_edges().trim_prefix("_").trim_suffix("_")


func _list(relative: String) -> Array:
	var path: String = _snapshot.path_join(relative)
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Array:
		_report.errors.append("%s is not a JSON list." % path)
		return []
	return parsed


func _by_id(relative: String) -> Dictionary:
	var result: Dictionary = {}
	for entry: Variant in _list(relative):
		if entry is Dictionary and (entry as Dictionary).has("id"):
			result[String(entry["id"])] = entry
	return result


func _write(path: String, data: Dictionary) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		_report.errors.append("Cannot write %s." % path)
		return
	file.store_string(JSON.stringify(data, "\t") + "\n")

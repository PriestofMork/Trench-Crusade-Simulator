class_name Unit
extends RefCounted
## One unit, as data (data/units/<id>.json, and data/private/units/ when
## present; docs/rules/units.md, ruling 1 of brief 011): a name, its base
## size (mm), Movement and movement type, Ranged, Melee and its own Armour,
## melee and ranged hands (2 each unless stated), its faction and rank
## keywords (stored and shown; they only matter where an item restriction
## names them), its model keywords (KeywordRegistry), its abilities
## (AbilityRegistry), its equipment rules (EquipmentRule), the items it
## always comes with, and builder fields (cost, limit, restrictions) that
## may be empty. Never changed once read.
##
## A model on the table is a unit plus the items it carries (ruling 5):
## profile() builds what the model gets, loadout_error() checks the items.
##
## Data:
##   {"name": "Drill Trooper", "base": 32, "movement": 6,
##    "movement_type": "infantry", "ranged": 0, "melee": 0, "armour": 0,
##    "melee_hands": 2, "ranged_hands": 2, "faction": ["TEST LEAGUE"],
##    "rank": "TROOPER", "keywords": [{"regenerate": 1}], "abilities": ["agile"],
##    "equipment_rules": [{"categories": ["ranged", "grenade"], "only": [...]}],
##    "pre_equipped": [], "cost": null, "limit": null, "restrictions": []}

const DEFAULT_MOVEMENT_TYPE: String = "infantry"

var id: StringName
var name: String
var base_mm: int
var movement: float
var movement_type: String = DEFAULT_MOVEMENT_TYPE
var ranged: int = 0
var melee: int = 0
## Its own Armour, before items (ruling 4).
var armour: int = 0
var melee_hands: int = Profile.HANDS
var ranged_hands: int = Profile.HANDS
## Faction keywords ("NEW ANTIOCH"), normalised (ItemRestrictions).
var factions: PackedStringArray = PackedStringArray()
## Rank keyword ("ELITE", "TROOPER"), normalised, or "".
var rank: String = ""
var keywords: Array[KeywordEntry] = []
var abilities: Array[Ability] = []
## Empty: it may take everything.
var equipment_rules: Array[EquipmentRule] = []
var pre_equipped: Array[StringName] = []
## For the warband builder later; null (or empty) when not given.
var cost: Variant = null
var limit: Variant = null
var restrictions: Variant = null


## Every keyword it has, as item restrictions compare them: faction, rank,
## then its model keywords ("REGENERATE").
func tags() -> PackedStringArray:
	var result: PackedStringArray = factions.duplicate()
	if rank != "":
		result.append(rank)
	for entry: KeywordEntry in keywords:
		result.append(ItemRestrictions.normalised(String(entry.id())))
	return result


## Why `item_ids` (the items it takes, on top of the pre-equipped ones) are
## not a loadout this unit may have, or "": every item known, each one allowed
## by the item's own restriction and the unit's equipment rules, then what
## Profile.error() checks (at most one armour item, HEAVY, hands).
func loadout_error(item_ids: Array[StringName], catalog: ItemCatalog) -> String:
	var tags_now: PackedStringArray = tags()
	for item_id: StringName in item_ids:
		var item: Weapon = catalog.get_item(item_id)
		if item == null:
			return "Unknown item '%s'." % item_id
		var error: String = item.restrictions.error(tags_now, item.name, name)
		if error != "":
			return error
		for rule: EquipmentRule in equipment_rules:
			error = rule.error(item, catalog, name)
			if error != "":
				return error
	return profile(item_ids, catalog).error(catalog)


## The profile of a model of this unit carrying `item_ids` (after the
## pre-equipped items): its characteristics from the unit, its weapons and
## its other items split by category. Unknown items are left out (see
## loadout_error()).
func profile(item_ids: Array[StringName], catalog: ItemCatalog) -> Profile:
	var weapons: Array[StringName] = []
	var equipment: Array[StringName] = []
	for item_id: StringName in pre_equipped + item_ids:
		var item: Weapon = catalog.get_item(item_id)
		if item == null:
			continue
		if item.is_equipment():
			equipment.append(item_id)
		else:
			weapons.append(item_id)
	var result: Profile = Profile.new(movement, ranged, melee, armour, weapons, equipment, keywords, melee_hands, ranged_hands)
	result.unit = self
	result.abilities = abilities.duplicate()
	return result


## From its data, or null with the reasons naming `source` added to `errors`.
## The items its equipment rules and pre-equipped list name must be in
## `catalog`.
static func parse(p_id: StringName, data: Dictionary, catalog: ItemCatalog, source: String, errors: PackedStringArray) -> Unit:
	var unit: Unit = Unit.new()
	unit.id = p_id
	var where: String = "%s: unit '%s'" % [source, p_id]
	for key: String in ["profile", "weapons", "items"]:
		if data.has(key):
			errors.append("%s has \"%s\"; a unit gives its characteristics as fields of its own, and models list their items." % [where, key])
			return null
	for key: String in ["name", "base", "movement", "ranged", "melee", "armour"]:
		if not data.has(key):
			errors.append("%s has no \"%s\"." % [where, key])
			return null
	unit.name = String(data["name"])
	unit.base_mm = int(data["base"])
	if not BaseSizes.is_known(unit.base_mm):
		errors.append("%s: unknown base size %d mm." % [where, unit.base_mm])
		return null
	unit.movement = float(data["movement"])
	unit.movement_type = String(data.get("movement_type", DEFAULT_MOVEMENT_TYPE))
	unit.ranged = int(data["ranged"])
	unit.melee = int(data["melee"])
	unit.armour = int(data["armour"])
	unit.melee_hands = int(data.get("melee_hands", Profile.HANDS))
	unit.ranged_hands = int(data.get("ranged_hands", Profile.HANDS))
	if unit.movement < 0.0 or unit.armour < 0 or unit.melee_hands < 0 or unit.ranged_hands < 0:
		errors.append("%s: Movement, Armour and hands must not be negative." % where)
		return null
	var raw_factions: Variant = data.get("faction", [])
	if raw_factions is String:
		raw_factions = [raw_factions]
	if not raw_factions is Array:
		errors.append("%s: \"faction\" must be a keyword or a list of them." % where)
		return null
	for faction: Variant in raw_factions:
		unit.factions.append(ItemRestrictions.normalised(String(faction)))
	if data.has("rank"):
		if not data["rank"] is String:
			errors.append("%s: \"rank\" must be one keyword (ELITE, TROOPER)." % where)
			return null
		unit.rank = ItemRestrictions.normalised(String(data["rank"]))
	var keyword_errors: PackedStringArray = PackedStringArray()
	unit.keywords = KeywordRegistry.standard().parse(data.get("keywords", []), Keyword.Holder.MODEL, -1, where, keyword_errors)
	if not keyword_errors.is_empty():
		errors.append_array(keyword_errors)
		return null
	var ability_errors: PackedStringArray = PackedStringArray()
	unit.abilities = AbilityRegistry.standard().parse(data.get("abilities", []), where, ability_errors)
	if not ability_errors.is_empty():
		errors.append_array(ability_errors)
		return null
	var raw_rules: Variant = data.get("equipment_rules", [])
	if not raw_rules is Array:
		errors.append("%s: \"equipment_rules\" must be a list (empty: it may take everything)." % where)
		return null
	for raw: Variant in raw_rules:
		var rule: EquipmentRule = EquipmentRule.parse(raw, catalog, where, errors)
		if rule == null:
			return null
		unit.equipment_rules.append(rule)
	var raw_items: Variant = data.get("pre_equipped", [])
	if not raw_items is Array:
		errors.append("%s: \"pre_equipped\" must be a list of item ids." % where)
		return null
	for item: Variant in raw_items:
		var item_id: StringName = StringName(String(item))
		if not catalog.has(item_id):
			errors.append("%s: pre-equipped item '%s' is unknown." % [where, item_id])
			return null
		unit.pre_equipped.append(item_id)
	unit.cost = data.get("cost", null)
	unit.limit = data.get("limit", null)
	unit.restrictions = data.get("restrictions", null)
	return unit

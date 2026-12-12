class_name Unit
extends RefCounted
## One unit, as data (data/units/<id>.json, and data/private/units/ when
## present; docs/rules/units.md, ruling 1 of brief 011): a name, its base
## size (mm), Movement and movement type, Ranged, Melee and its own Armour,
## melee and ranged hands (2 each unless stated), one list of tags (brief
## 013b: its faction and rank, its model keywords and its abilities, told
## apart by the TagRegistry), its equipment rules (LoadoutRule), the items it
## always comes with, and builder fields (cost, limit, restrictions) that
## may be empty. Never changed once read.
##
## A model on the table is a unit plus the items it carries (ruling 5):
## profile() builds what the model gets, loadout_error() checks the items.
##
## Data:
##   {"name": "Drill Trooper", "base": 32, "movement": 6,
##    "movement_type": "infantry", "ranged": 0, "melee": 0, "armour": 0,
##    "melee_hands": 2, "ranged_hands": 2,
##    "tags": ["TEST LEAGUE", "TROOPER", "REGENERATE(1)", "Agile"],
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
## Faction keywords ("NEW ANTIOCH"), normalised (LoadoutRule.normalised()).
var factions: PackedStringArray = PackedStringArray()
## Rank keyword ("ELITE", "TROOPER"), normalised, or "".
var rank: String = ""
var keywords: Array[KeywordEntry] = []
var abilities: Array[Ability] = []
## Empty: it may take everything.
var equipment_rules: Array[LoadoutRule] = []
var pre_equipped: Array[StringName] = []
## Fixed kit to choose (ruling 4 of brief 013; the Mechanised Heavy Infantry's
## armour): each option a list of items and its extra cost. A model of this
## unit carries exactly one option's items, listed with its items; they are
## its fixed kit, so neither its equipment rules nor the items' own
## restrictions apply to them. Empty: no choice.
var kit_options: Array[Dictionary] = []
## What it has that the game does not implement yet (NotImplemented).
var not_implemented: Array[Dictionary] = []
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
		result.append(LoadoutRule.normalised(String(entry.id())))
	return result


## Why `item_ids` (the items it takes, on top of the pre-equipped ones) are
## not a loadout this unit may have, or "": every item known, each one allowed
## by the item's own restriction and the unit's equipment rules, then what
## Profile.error() checks (at most one armour item, HEAVY, hands).
##
## Brief 013: the rules are LoadoutRule lists (the unit's on each item it
## takes, each item's own on itself), with everything the model carries and
## `costs` (an item's cost by id, for the warband's faction; else its own)
## as their context. With kit options, exactly one option's items must be
## among `item_ids` (fixed kit, like pre-equipped items: not checked). The
## abilities its items give may refuse the loadout (Bulky: no Trench Shield).
## Fixed armour fills the one armour slot, so no other armour fits
## (Profile.error()).
func loadout_error(item_ids: Array[StringName], catalog: ItemCatalog, costs: Dictionary = {}) -> String:
	var errors: PackedStringArray = loadout_errors(item_ids, catalog, costs)
	return errors[0] if not errors.is_empty() else ""


## Every reason loadout_error() would give, in the same order (brief 022: the
## warband builder lists them all); empty if the loadout is fine.
func loadout_errors(item_ids: Array[StringName], catalog: ItemCatalog, costs: Dictionary = {}) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var kit: Array[StringName] = kit_items(item_ids)
	if not kit_options.is_empty() and kit.is_empty():
		var texts: PackedStringArray = PackedStringArray()
		for option: Dictionary in kit_options:
			var names: PackedStringArray = PackedStringArray()
			for id: Variant in option["items"]:
				var item: Weapon = catalog.get_item(StringName(String(id)))
				names.append(item.name if item != null else String(id))
			texts.append(" + ".join(names))
		result.append("%s always has exactly one of: %s." % [name, ", ".join(texts)])
	var carried: Array[Weapon] = []
	for item_id: StringName in pre_equipped + item_ids:
		var item: Weapon = catalog.get_item(item_id)
		if item == null:
			result.append("Unknown item '%s'." % item_id)
			return result
		carried.append(item)
	var context: LoadoutRule.Context = LoadoutRule.Context.new(self, carried, catalog, costs)
	for item_id: StringName in item_ids:
		if kit.has(item_id):
			continue
		var item: Weapon = catalog.get_item(item_id)
		var error: String = LoadoutRule.first_error(item.restrictions, context, item)
		if error == "":
			error = LoadoutRule.first_error(equipment_rules, context, item)
		if error != "" and not result.has(error):
			result.append(error)
	for item: Weapon in carried:
		for ability: Ability in item.abilities:
			var error: String = ability.loadout_error(item, carried)
			if error != "" and not result.has(error):
				result.append(error)
	var profile_error: String = profile(item_ids, catalog).error(catalog)
	if profile_error != "":
		result.append(profile_error)
	return result


## The items of `item_ids` that are this unit's chosen kit option: the
## items of the one option all of whose items are there; empty if none is,
## or if several are.
func kit_items(item_ids: Array[StringName]) -> Array[StringName]:
	var chosen: Array[StringName] = []
	var count: int = 0
	for option: Dictionary in kit_options:
		var all_in: bool = true
		for id: Variant in option["items"]:
			if not item_ids.has(StringName(String(id))):
				all_in = false
		if all_in:
			count += 1
			chosen.clear()
			for id: Variant in option["items"]:
				chosen.append(StringName(String(id)))
	return chosen if count == 1 else ([] as Array[StringName])


## The base a model of this unit carrying `item_ids` stands on, in mm: the
## unit's, or larger if an ability of its items says so (Bulky: 40 mm).
func base_for(item_ids: Array[StringName], catalog: ItemCatalog) -> int:
	var result: int = base_mm
	for item_id: StringName in pre_equipped + item_ids:
		var item: Weapon = catalog.get_item(item_id)
		if item == null:
			continue
		for ability: Ability in item.abilities:
			result = ability.base_mm(result)
	return result


## The profile of a model of this unit carrying `item_ids` (after the
## pre-equipped items): its characteristics from the unit, its weapons and
## its other items split by category. Unknown items are left out (see
## loadout_error()).
func profile(
	item_ids: Array[StringName], catalog: ItemCatalog, upgrades: Array[StringName] = [], ammunition: Dictionary = {}
) -> Profile:
	var weapons: Array[StringName] = []
	var equipment: Array[StringName] = []
	# Brief 024: the weapon each ammunition goes on is carried loaded (once).
	var loading: Dictionary = {}
	for ammo: Variant in ammunition:
		loading[StringName(String(ammunition[ammo]))] = StringName(String(ammo))
	for item_id: StringName in pre_equipped + item_ids:
		var item: Weapon = catalog.get_item(item_id)
		if item == null:
			continue
		if item.is_equipment():
			equipment.append(item_id)
		elif loading.has(item_id):
			weapons.append(Ammunition.loaded_id(item_id, loading[item_id]))
			loading.erase(item_id)
		else:
			weapons.append(item_id)
	# The model keywords and abilities its items give it (brief 013).
	var model_keywords: Array[KeywordEntry] = keywords.duplicate()
	model_keywords.append_array(upgrade_keywords(upgrades))
	var model_abilities: Array[Ability] = abilities.duplicate()
	for item_id: StringName in pre_equipped + item_ids:
		var item: Weapon = catalog.get_item(item_id)
		if item == null:
			continue
		for entry: KeywordEntry in item.model_keywords:
			var listed: bool = false
			for other: KeywordEntry in model_keywords:
				if other.id() == entry.id() and str(other.value) == str(entry.value):
					listed = true
			if not listed:
				model_keywords.append(entry)
		for ability: Ability in item.abilities:
			if not model_abilities.has(ability):
				model_abilities.append(ability)
	# Weapons an ability gives it to use instead of its others (the Shovel; brief 023).
	for ability: Ability in model_abilities:
		for id: StringName in ability.alternative_melee_weapons():
			if not weapons.has(id):
				weapons.append(id)
	# Characteristics an upgrade changes (brief 024: the Legionnaire's +1).
	var stats: Dictionary = {"ranged": ranged, "melee": melee}
	for upgrade: StringName in upgrades:
		var by: Ability = upgrade_ability(upgrade)
		if by != null:
			stats.merge(by.upgrade_stats(upgrade), true)
	var result: Profile = Profile.new(movement, int(stats["ranged"]), int(stats["melee"]), armour, weapons, equipment, model_keywords, melee_hands, ranged_hands)
	result.unit = self
	result.abilities = model_abilities
	return result


## The ability of this unit that offers upgrade `upgrade_id` (brief 023:
## Trench Mole), or null.
func upgrade_ability(upgrade_id: StringName) -> Ability:
	for ability: Ability in abilities:
		if upgrade_id != &"" and ability.upgrade_ids().has(upgrade_id):
			return ability
	return null


## The upgrades this unit offers (Ability.upgrade_id()).
func upgrade_abilities() -> Array[Ability]:
	var result: Array[Ability] = []
	for ability: Ability in abilities:
		if not ability.upgrade_ids().is_empty():
			result.append(ability)
	return result


## The model keywords `upgrades` give a model of this unit (a Trench Mole: INFILTRATOR).
func upgrade_keywords(upgrades: Array[StringName]) -> Array[KeywordEntry]:
	var result: Array[KeywordEntry] = []
	for upgrade: StringName in upgrades:
		var ability: Ability = upgrade_ability(upgrade)
		if ability != null:
			result.append_array(ability.upgrade_keywords())
	return result


## Why a model of this unit may not take `upgrades`, or "".
func upgrades_error(upgrades: Array[StringName]) -> String:
	var seen: Array[StringName] = []
	var by: Array[Ability] = []
	for upgrade: StringName in upgrades:
		var ability: Ability = upgrade_ability(upgrade)
		if ability == null:
			return "%s has no upgrade '%s'." % [name, upgrade]
		if seen.has(upgrade):
			return "Upgrade '%s' is listed twice." % upgrade
		if by.has(ability):
			# Brief 024: one option of an upgrade (the Legionnaire: Ranged or Melee).
			return "%s: choose one option only." % ability.upgrade_label()
		seen.append(upgrade)
		by.append(ability)
	return ""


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
	for key: String in ["faction", "rank", "keywords", "abilities"]:
		if data.has(key):
			errors.append("%s has \"%s\"; faction, rank, keywords and abilities are its \"tags\"." % [where, key])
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
	if not data.get("tags", []) is Array:
		errors.append("%s: \"tags\" must be a list of tags." % where)
		return null
	if not unit.read_tags(data.get("tags", []), where, errors):
		return null
	var rule_errors: PackedStringArray = PackedStringArray()
	unit.equipment_rules = LoadoutRule.parse_list(data.get("equipment_rules", []), catalog, where, rule_errors)
	if not rule_errors.is_empty():
		errors.append_array(rule_errors)
		return null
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
	var raw_kit: Variant = data.get("kit_options", [])
	if not raw_kit is Array:
		errors.append("%s: \"kit_options\" must be a list of {\"items\": [...], \"cost\": n}." % where)
		return null
	for option: Variant in raw_kit:
		if not option is Dictionary or not (option as Dictionary).get("items") is Array or (option["items"] as Array).is_empty():
			errors.append("%s: a kit option needs \"items\", a list of item ids." % where)
			return null
		for item: Variant in option["items"]:
			if not catalog.has(StringName(String(item))):
				errors.append("%s: kit option item '%s' is unknown." % [where, item])
				return null
		unit.kit_options.append({"items": (option["items"] as Array).duplicate(), "cost": option.get("cost", 0)})
	unit.not_implemented = NotImplemented.parse(data.get("not_implemented", []), where, errors)
	if unit.not_implemented.size() == 1 and unit.not_implemented[0].has(NotImplemented.ERROR):
		return null
	unit.cost = data.get("cost", null)
	unit.limit = data.get("limit", null)
	unit.restrictions = data.get("restrictions", null)
	return unit


## Reads `raw` (the tag texts) into factions, rank, keywords and abilities;
## false, with the reasons added to `errors`, if any is refused.
func read_tags(raw: Array, where: String, errors: PackedStringArray) -> bool:
	var registry: TagRegistry = TagRegistry.standard()
	var seen: Array[String] = []
	for value: Variant in raw:
		if not (value is String or value is StringName):
			errors.append("%s: a tag must be text, got %s." % [where, str(value)])
			return false
		var tag: DataTag = DataTag.parse(String(value), where, errors)
		if tag == null:
			return false
		if seen.has(tag.key):
			errors.append("%s: tag '%s' is listed twice." % [where, tag.text])
			return false
		seen.append(tag.key)
		var found: RefCounted = registry.lookup(tag.key)
		if found == null:
			errors.append("%s: unknown tag '%s'." % [where, tag.text])
			return false
		if found is Ability:
			if tag.form != DataTag.Form.PLAIN:
				errors.append("%s: ability '%s' takes no value." % [where, tag.text])
				return false
			abilities.append(found as Ability)
		elif found is Keyword:
			var keyword: Keyword = found
			if keyword.holder != Keyword.Holder.MODEL:
				errors.append("%s: '%s' is a weapon keyword, not one for a model." % [where, tag.text])
				return false
			var entry: KeywordEntry = KeywordRegistry.standard().entry_from_tag(keyword, tag, Keyword.Holder.MODEL, -1, where, errors)
			if entry == null:
				return false
			keywords.append(entry)
		else:
			var property_tag: PropertyTag = found
			if tag.form != DataTag.Form.PLAIN:
				errors.append("%s: tag '%s' takes no value." % [where, tag.text])
				return false
			match property_tag.group:
				PropertyTag.Group.FACTION:
					factions.append(LoadoutRule.normalised(property_tag.label))
				PropertyTag.Group.RANK:
					if rank != "":
						errors.append("%s has two ranks (%s, %s)." % [where, rank, property_tag.label])
						return false
					rank = LoadoutRule.normalised(property_tag.label)
				_:
					errors.append("%s: '%s' is an item's tag, not a unit's." % [where, tag.text])
					return false
	KeywordRegistry.warn_yielding(keywords, where)
	return true


## Its tags as written in data and shown: factions, rank, model keywords,
## abilities ("TEST LEAGUE", "ELITE", "REGENERATE(1)", "Aim").
func tag_texts() -> PackedStringArray:
	var result: PackedStringArray = factions.duplicate()
	if rank != "":
		result.append(rank)
	for entry: KeywordEntry in keywords:
		result.append(entry.tag_text())
	for ability: Ability in abilities:
		result.append(ability.label)
	return result

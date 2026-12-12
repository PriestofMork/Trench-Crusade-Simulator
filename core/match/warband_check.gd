class_name WarbandCheck
extends RefCounted
## Brief 022, ruling 1: the one check of a warband against its faction
## (docs/rules/warband-building.md). It gives each model's cost in ducats and
## glory and the rules it breaks, and the whole warband's cost and the rules
## it breaks, each with a plain reason naming the unit or item, the limit and
## the count. The builder shows it; Warband.parse() refuses a warband it finds
## anything wrong with (loading for a match, a joiner's warband online), so
## the two never disagree.
##
## Without a faction only each model's loadout is checked (its unit's own
## equipment rules, the items' restrictions, armour and shields, hands):
## there is no roster, armoury or price list to check the rest against.

const DEFAULT_DUCATS: int = 700
const DEFAULT_GLORY: int = 0
const GLORY: String = "glory"
const DUCATS: String = "ducats"


## One model: what it costs and what is wrong with it.
class ModelCheck:
	extends RefCounted
	var ducats: int = 0
	var glory: int = 0
	var problems: PackedStringArray = PackedStringArray()


var models: Array[ModelCheck] = []
var ducats: int = 0
var glory: int = 0
var budget_ducats: int = DEFAULT_DUCATS
var budget_glory: int = DEFAULT_GLORY
## What is wrong with the warband as a whole (roster, item limits, budget).
var problems: PackedStringArray = PackedStringArray()
## How many of each unit, and of each bought item, it has.
var unit_counts: Dictionary[StringName, int] = {}
var item_counts: Dictionary[StringName, int] = {}


func is_legal() -> bool:
	return all_problems().is_empty()


## Every problem: each model's (named by `labels`, one per model, else
## "Model n"), then the warband's.
func all_problems(labels: PackedStringArray = PackedStringArray()) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for i: int in models.size():
		var label: String = labels[i] if i < labels.size() else "Model %d" % (i + 1)
		for problem: String in models[i].problems:
			result.append("%s: %s" % [label, problem])
	result.append_array(problems)
	return result


## Checks `warband` (its faction, budget and models; null faction: loadouts only).
static func run(warband: Warband, units: UnitCatalog, items: ItemCatalog) -> WarbandCheck:
	var check: WarbandCheck = WarbandCheck.new()
	var faction: Faction = warband.faction
	check.budget_ducats = warband.budget_ducats
	check.budget_glory = warband.budget_glory
	var costs: Dictionary = faction.costs() if faction != null else {}
	for entry: Warband.Entry in warband.entries:
		var model: ModelCheck = _check_model(entry, faction, costs, units, items, check.item_counts)
		check.models.append(model)
		check.ducats += model.ducats
		check.glory += model.glory
		check.unit_counts[entry.unit_id] = check.unit_counts.get(entry.unit_id, 0) + 1
	if warband.entries.is_empty():
		check.problems.append("A warband needs at least one model.")
	# Brief 023: Fireteams, and upgrades with a warband limit (Trench Mole).
	_add(check.problems, Fireteams.pairs_error(warband.fireteams, warband.entries.size(), faction.fireteams if faction != null else Fireteams.MAX_TEAMS))
	_check_upgrades(warband, check, units)
	if faction == null:
		return check
	for unit_id: StringName in faction.units:
		var roster: Faction.UnitEntry = faction.units[unit_id]
		var count: int = check.unit_counts.get(unit_id, 0)
		var unit_name: String = _unit_name(unit_id, units)
		if count < roster.min_count:
			check.problems.append("%s: at least %d per warband, you have %d." % [unit_name, roster.min_count, count])
		var most: int = roster_max(warband, check, unit_id, roster.max_count, units)
		if most >= 0 and count > most:
			check.problems.append("%s: at most %d per warband, you have %d." % [unit_name, most, count])
	for item_id: StringName in check.item_counts:
		var limit: int = faction.items[item_id].limit
		if limit > 0 and check.item_counts[item_id] > limit:
			check.problems.append("%s: at most %d per warband, you have %d." % [_item_name(item_id, items), limit, check.item_counts[item_id]])
	if check.ducats > check.budget_ducats:
		check.problems.append("Ducats: at most %d, you have spent %d." % [check.budget_ducats, check.ducats])
	if check.glory > check.budget_glory:
		check.problems.append("Glory: at most %d, you have spent %d." % [check.budget_glory, check.glory])
	return check


## Why model `index` of `warband` cannot take `item_id` as well, or "" (the
## builder greys the item out with this reason): a rule its loadout would
## break that it does not break now, or the item's warband limit reached.
## `check` is run() of the warband as it is.
static func item_refusal(warband: Warband, check: WarbandCheck, index: int, item_id: StringName, units: UnitCatalog, items: ItemCatalog) -> String:
	var entry: Warband.Entry = warband.entries[index]
	var faction: Faction = warband.faction
	if faction != null:
		if not faction.items.has(item_id):
			return "%s is not in the %s armoury." % [_item_name(item_id, items), faction.name]
		var limit: int = faction.items[item_id].limit
		var have: int = check.item_counts.get(item_id, 0)
		if limit > 0 and have >= limit:
			return "%s: at most %d per warband, you have %d." % [_item_name(item_id, items), limit, have]
	var trial: Warband.Entry = Warband.Entry.new()
	trial.unit_id = entry.unit_id
	trial.items = entry.items.duplicate()
	trial.items.append(item_id)
	var counts: Dictionary[StringName, int] = {}
	var costs: Dictionary = faction.costs() if faction != null else {}
	var after: ModelCheck = _check_model(trial, faction, costs, units, items, counts)
	var now: PackedStringArray = check.models[index].problems
	for problem: String in after.problems:
		if not now.has(problem):
			return problem
	return ""


## What `item_id` costs on a model of `unit_id`: [amount, DUCATS or GLORY].
## The unit's own price for it first (the faction's item_costs), then the
## armoury's, then the item's own; no price is 0.
static func item_cost(faction: Faction, unit_id: StringName, item_id: StringName, items: ItemCatalog) -> Array:
	var cost: Variant = null
	var kind: String = DUCATS
	if faction != null and faction.items.has(item_id):
		cost = faction.items[item_id].cost
		kind = GLORY if faction.items[item_id].cost_type == GLORY else DUCATS
	if faction != null and faction.units.has(unit_id) and faction.units[unit_id].item_costs.has(item_id):
		cost = faction.units[unit_id].item_costs[item_id]
	if cost == null and faction == null:
		var item: Weapon = items.get_item(item_id)
		cost = item.cost if item != null else null
	return [amount(cost), kind]


## What a model of `unit_id` costs before its items (ducats).
static func unit_cost(faction: Faction, unit_id: StringName, units: UnitCatalog) -> int:
	if faction != null and faction.units.has(unit_id):
		return amount(faction.units[unit_id].cost)
	var unit: Unit = units.get_unit(unit_id)
	return amount(unit.cost) if unit != null and faction == null else 0


static func _check_model(
	entry: Warband.Entry, faction: Faction, costs: Dictionary, units: UnitCatalog, items: ItemCatalog, item_counts: Dictionary[StringName, int]
) -> ModelCheck:
	var model: ModelCheck = ModelCheck.new()
	var unit: Unit = units.get_unit(entry.unit_id)
	if unit == null:
		model.problems.append("Unknown unit '%s'." % entry.unit_id)
		return model
	model.ducats = unit_cost(faction, entry.unit_id, units)
	if faction != null and not faction.units.has(entry.unit_id):
		model.problems.append("%s is not on the %s roster." % [unit.name, faction.name])
	# The chosen kit option: its own price, never the items' (they are fixed kit).
	var kit: Array[StringName] = unit.kit_items(entry.items)
	for option: Dictionary in unit.kit_options:
		var same: bool = (option["items"] as Array).size() == kit.size()
		for id: Variant in option["items"]:
			if not kit.has(StringName(String(id))):
				same = false
		if same and not kit.is_empty():
			model.ducats += amount(option.get("cost", 0))
	var carried: Array[Weapon] = []
	for item_id: StringName in unit.pre_equipped + entry.items:
		var item: Weapon = items.get_item(item_id)
		if item != null:
			carried.append(item)
	for item_id: StringName in entry.items:
		if kit.has(item_id):
			continue
		var price: Array = item_cost(faction, entry.unit_id, item_id, items)
		if price[1] == GLORY:
			model.glory += price[0]
		else:
			model.ducats += price[0]
		if faction == null:
			continue
		var item: Weapon = items.get_item(item_id)
		if item == null:
			continue
		if not faction.items.has(item_id):
			_add(model.problems, "%s is not in the %s armoury." % [item.name, faction.name])
			continue
		item_counts[item_id] = item_counts.get(item_id, 0) + 1
		var context: LoadoutRule.Context = LoadoutRule.Context.new(unit, carried, items, costs)
		_add(model.problems, LoadoutRule.first_error(faction.items[item_id].restrictions, context, item))
	for problem: String in unit.loadout_errors(entry.items, items, costs):
		_add(model.problems, problem)
	_add(model.problems, unit.upgrades_error(entry.upgrades))
	# Brief 024: each ammunition goes on one weapon it may go on.
	_add(model.problems, Ammunition.assignment_error(entry.ammunition, unit.pre_equipped + entry.items, items))
	for upgrade: StringName in entry.upgrades:
		var ability: Ability = unit.upgrade_ability(upgrade)
		if ability != null:
			model.ducats += ability.upgrade_cost()
	return model


## Each upgrade's warband limit (Trench Mole: 2, or 3 when the warband's
## other models cost 1,000 ducats or more; brief 024, the Legionnaire: no
## more than the Troopers without it). Counted per ability, whichever of its
## options (Ranged or Melee) a model took.
static func _check_upgrades(warband: Warband, check: WarbandCheck, units: UnitCatalog) -> void:
	var counts: Dictionary[StringName, int] = {}
	var abilities: Dictionary[StringName, Ability] = {}
	for entry: Warband.Entry in warband.entries:
		var unit: Unit = units.get_unit(entry.unit_id)
		for upgrade: StringName in entry.upgrades:
			var ability: Ability = unit.upgrade_ability(upgrade) if unit != null else null
			if ability == null:
				continue
			counts[ability.id] = counts.get(ability.id, 0) + 1
			abilities[ability.id] = ability
	for ability_id: StringName in counts:
		var ability: Ability = abilities[ability_id]
		var others: int = 0
		var without: int = 0
		for i: int in warband.entries.size():
			var entry: Warband.Entry = warband.entries[i]
			if _has_upgrade_of(entry, ability):
				continue
			others += check.models[i].ducats
			var unit: Unit = units.get_unit(entry.unit_id)
			if unit != null and unit.abilities.has(ability):
				without += 1
		var limit: int = ability.upgrade_limit(others, without)
		if limit >= 0 and counts[ability_id] > limit:
			check.problems.append("%s: at most %d per warband (%s), you have %d." % [
				ability.upgrade_label(), limit, ability.upgrade_limit_text(others, without), counts[ability_id]
			])


static func _has_upgrade_of(entry: Warband.Entry, ability: Ability) -> bool:
	for upgrade: StringName in entry.upgrades:
		if ability.upgrade_ids().has(upgrade):
			return true
	return false


## Brief 024: the most models of `unit_id` the warband may have, the
## roster's maximum as its unit's abilities change it (Artillery Witch
## Battery: what the other models cost decides), -1 for none.
static func roster_max(warband: Warband, check: WarbandCheck, unit_id: StringName, base_max: int, units: UnitCatalog) -> int:
	var unit: Unit = units.get_unit(unit_id)
	if unit == null:
		return base_max
	var others: int = 0
	for i: int in warband.entries.size():
		if warband.entries[i].unit_id != unit_id:
			others += check.models[i].ducats
	var result: int = base_max
	for ability: Ability in unit.abilities:
		result = ability.roster_max(result, others)
	return result


static func _add(list: PackedStringArray, problem: String) -> void:
	if problem != "" and not list.has(problem):
		list.append(problem)


## A cost from data as a whole number (null or text: 0).
static func amount(cost: Variant) -> int:
	if cost is int or cost is float:
		return roundi(float(cost))
	return 0


static func _unit_name(unit_id: StringName, units: UnitCatalog) -> String:
	var unit: Unit = units.get_unit(unit_id)
	return unit.name if unit != null else String(unit_id)


static func _item_name(item_id: StringName, items: ItemCatalog) -> String:
	var item: Weapon = items.get_item(item_id)
	return item.name if item != null else String(item_id)

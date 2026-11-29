class_name Faction
extends RefCounted
## A faction's roster and armoury (brief 013, ruling 4), as the importer
## writes it (data/private/factions/<id>.json; public invented ones would go
## in data/factions/): which units it fields, with cost and how many (min,
## max), and which items its models may buy, with cost, a warband limit and
## per-faction restrictions (a LoadoutRule list: ELITE only, needs Machine
## Armour, needs a BAYONET LUG weapon; a warband_limit rule or "limit").
## Costs here are the costs max_cost rules compare. A warband that names its faction is
## checked against it when it loads (Warband).
##
## Data: {"name": "...", "keyword": "NEW ANTIOCH",
##        "units": {"yeoman": {"cost": 30, "min": 0, "max": 2, "item_costs": {...}}},
##        "items": {"sniper_rifle": {"cost": 35, "cost_type": "ducats", "limit": 3, "restrictions": {...}}}}

const FOLDER: String = "res://data/factions"
const PRIVATE_FOLDER: String = "res://data/private/factions"


## One unit of the roster.
class UnitEntry:
	extends RefCounted
	var cost: Variant = null
	var min_count: int = 0
	## -1: no limit.
	var max_count: int = -1


## One item of the armoury.
class ItemEntry:
	extends RefCounted
	var cost: Variant = null
	var cost_type: String = "ducats"
	## 0: no limit per warband.
	var limit: int = 0
	var restrictions: Array[LoadoutRule] = []


var id: StringName
var name: String = ""
var keyword: String = ""
var units: Dictionary[StringName, UnitEntry] = {}
var items: Dictionary[StringName, ItemEntry] = {}


## The faction file for `p_id` (public folder first, then private), or null
## with the reason in `errors`.
static func find(p_id: StringName, errors: PackedStringArray) -> Faction:
	# The id may come from a received warband: a plain id only, never a path.
	if not String(p_id).is_valid_ascii_identifier():
		errors.append("No faction '%s'." % String(p_id).left(40))
		return null
	for folder: String in [FOLDER, PRIVATE_FOLDER]:
		var path: String = folder.path_join(String(p_id) + ".json")
		if FileAccess.file_exists(path):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if not parsed is Dictionary:
				errors.append("%s is not a JSON object." % path)
				return null
			return parse(p_id, parsed, path, errors)
	errors.append("No faction file '%s' (in %s or %s)." % [p_id, FOLDER, PRIVATE_FOLDER])
	return null


static func parse(p_id: StringName, data: Dictionary, source: String, errors: PackedStringArray) -> Faction:
	var faction: Faction = Faction.new()
	faction.id = p_id
	faction.name = String(data.get("name", p_id))
	faction.keyword = String(data.get("keyword", ""))
	var raw_units: Variant = data.get("units", {})
	var raw_items: Variant = data.get("items", {})
	if not raw_units is Dictionary or not raw_items is Dictionary:
		errors.append("%s: \"units\" and \"items\" must be objects keyed by id." % source)
		return null
	for key: Variant in raw_units:
		var raw: Dictionary = raw_units[key] if raw_units[key] is Dictionary else {}
		var entry: UnitEntry = UnitEntry.new()
		entry.cost = raw.get("cost", null)
		entry.min_count = int(raw.get("min", 0))
		entry.max_count = int(raw.get("max", -1))
		faction.units[StringName(String(key))] = entry
	for key: Variant in raw_items:
		var raw: Dictionary = raw_items[key] if raw_items[key] is Dictionary else {}
		var entry: ItemEntry = ItemEntry.new()
		entry.cost = raw.get("cost", null)
		entry.cost_type = String(raw.get("cost_type", "ducats"))
		entry.limit = int(raw.get("limit", 0))
		var rule_errors: PackedStringArray = PackedStringArray()
		entry.restrictions = LoadoutRule.parse_list(raw.get("restrictions", []), null, "%s: item '%s'" % [source, key], rule_errors)
		if not rule_errors.is_empty():
			errors.append_array(rule_errors)
			return null
		for rule: LoadoutRule in entry.restrictions:
			entry.limit = maxi(entry.limit, rule.warband_limit())
		faction.items[StringName(String(key))] = entry
	return faction


## Item costs by id (for max_cost rules).
func costs() -> Dictionary:
	var result: Dictionary = {}
	for item_id: StringName in items:
		result[item_id] = items[item_id].cost
	return result


## Why a warband of this faction with `entries` (Warband.Entry) may not be,
## or "": every unit on the roster and within its min and max; every item a
## model buys (not its fixed kit) in the armoury, allowed by the armoury's
## restriction for that unit, and within the item's warband limit.
func warband_error(entries: Array, unit_catalog: UnitCatalog, item_catalog: ItemCatalog) -> String:
	var unit_counts: Dictionary[StringName, int] = {}
	var item_counts: Dictionary[StringName, int] = {}
	for i: int in entries.size():
		var entry: Warband.Entry = entries[i]
		var unit: Unit = unit_catalog.get_unit(entry.unit_id)
		if unit == null:
			continue
		var where: String = "model %d (%s)" % [i + 1, unit.name]
		if not units.has(entry.unit_id):
			return "%s: %s is not on the %s roster." % [where, unit.name, name]
		unit_counts[entry.unit_id] = unit_counts.get(entry.unit_id, 0) + 1
		var kit: Array[StringName] = unit.kit_items(entry.items)
		var carried: Array[Weapon] = []
		for item_id: StringName in unit.pre_equipped + entry.items:
			var item: Weapon = item_catalog.get_item(item_id)
			if item != null:
				carried.append(item)
		for item_id: StringName in entry.items:
			if kit.has(item_id):
				continue
			var item: Weapon = item_catalog.get_item(item_id)
			var item_name: String = item.name if item != null else String(item_id)
			if not items.has(item_id):
				return "%s: %s is not in the %s armoury." % [where, item_name, name]
			var context: LoadoutRule.Context = LoadoutRule.Context.new(unit, carried, item_catalog, costs())
			var error: String = LoadoutRule.first_error(items[item_id].restrictions, context, item)
			if error != "":
				return "%s: %s" % [where, error]
			item_counts[item_id] = item_counts.get(item_id, 0) + 1
	for unit_id: StringName in units:
		var entry: UnitEntry = units[unit_id]
		var count: int = unit_counts.get(unit_id, 0)
		var unit: Unit = unit_catalog.get_unit(unit_id)
		var unit_name: String = unit.name if unit != null else String(unit_id)
		if count < entry.min_count:
			return "A %s warband needs at least %d %s." % [name, entry.min_count, unit_name]
		if entry.max_count >= 0 and count > entry.max_count:
			return "A %s warband may have at most %d %s, not %d." % [name, entry.max_count, unit_name, count]
	for item_id: StringName in item_counts:
		var limit: int = items[item_id].limit
		if limit > 0 and item_counts[item_id] > limit:
			var item: Weapon = item_catalog.get_item(item_id)
			return "A %s warband may take at most %d %s, not %d." % [name, limit, item.name if item != null else String(item_id), item_counts[item_id]]
	return ""

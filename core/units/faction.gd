class_name Faction
extends RefCounted
## A faction's roster and armoury (brief 013, ruling 4), as the importer
## writes it (data/private/factions/<id>.json; public invented ones would go
## in data/factions/): which units it fields, with cost and how many (min,
## max), and which items its models may buy, with cost, a warband limit and
## per-faction restrictions (a LoadoutRule list: ELITE only, needs Machine
## Armour, needs a BAYONET LUG weapon; a warband_limit rule or "limit").
## Costs here are the costs max_cost rules compare. A warband that names its faction is
## checked against it when it loads (Warband, WarbandCheck).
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
	## What an item costs on this unit when it differs from the armoury's
	## price (item id -> cost; the Yeoman's Bolt Action Rifle).
	var item_costs: Dictionary = {}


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
## How many Fireteams its warbands may form (brief 023; "fireteams" in data, 0 when not given).
var fireteams: int = 0
var units: Dictionary[StringName, UnitEntry] = {}
var items: Dictionary[StringName, ItemEntry] = {}


## The faction files there are (public folder first, then private), by file name.
static func files() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for folder: String in [FOLDER, PRIVATE_FOLDER]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var names: PackedStringArray = DirAccess.get_files_at(folder)
		names.sort()
		for file: String in names:
			if file.get_extension() == "json":
				result.append(folder.path_join(file))
	return result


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
			var parsed: Variant = DataFile.read_object(path, errors)
			if parsed == null:
				return null
			return parse(p_id, parsed, path, errors)
	errors.append("No faction file '%s' (in %s or %s)." % [p_id, FOLDER, PRIVATE_FOLDER])
	return null


static func parse(p_id: StringName, data: Dictionary, source: String, errors: PackedStringArray) -> Faction:
	var faction: Faction = Faction.new()
	faction.id = p_id
	faction.name = String(data.get("name", p_id))
	faction.keyword = String(data.get("keyword", ""))
	faction.fireteams = int(data.get("fireteams", 0))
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
		var raw_costs: Variant = raw.get("item_costs", {})
		if raw_costs is Dictionary:
			for item_key: Variant in raw_costs:
				entry.item_costs[StringName(String(item_key))] = raw_costs[item_key]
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

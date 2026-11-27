class_name Warband
extends RefCounted
## A warband (ruling 1 of brief 012): a data file with a name and a list of
## models, each a unit id plus the item ids it takes (the brief 011 format of
## a table model, without a position or player). Public invented examples are
## in data/warbands/; real ones may be in data/private/warbands/ (gitignored),
## listed when that folder exists. Files only: there is no builder yet.
##
## Format: {"name": "...", "models": [{"unit": "drill_trooper", "items":
## ["bolt_carbine", "hook_blade"]}, ...]}, with an optional "name" per model.
## Brief 013: an optional "faction" (a Faction id, data/private/factions/)
## checks the warband against that faction's roster and armoury (units,
## min and max, items bought, restrictions, item limits) when it loads.

const FOLDER: String = "res://data/warbands"
const PRIVATE_FOLDER: String = "res://data/private/warbands"


## One model of the warband.
class Entry:
	extends RefCounted
	var unit_id: StringName
	var items: Array[StringName] = []
	var name: String = ""


var id: StringName = &""
var name: String = ""
var path: String = ""
## Whether it came from data/private/.
var private: bool = false
var entries: Array[Entry] = []
## The faction it was checked against, or null.
var faction: Faction = null


## The warband files there are: public ones first, then private ones (when
## that folder exists), each sorted by file name.
static func files(folder: String = FOLDER, private_folder: String = PRIVATE_FOLDER) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for each: String in [folder, private_folder]:
		if each == "" or not DirAccess.dir_exists_absolute(each):
			continue
		var names: PackedStringArray = DirAccess.get_files_at(each)
		names.sort()
		for file: String in names:
			if file.get_extension() == "json":
				result.append(each.path_join(file))
	return result


## The warband in `path`, or null with the reasons in `errors`.
static func load_file(path: String, units: UnitCatalog, items: ItemCatalog, errors: PackedStringArray) -> Warband:
	if not FileAccess.file_exists(path):
		errors.append("%s: no such warband file." % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		errors.append("%s is not a JSON object." % path)
		return null
	var warband: Warband = parse(StringName(path.get_file().get_basename()), parsed, units, items, path, errors)
	if warband != null:
		warband.path = path
		warband.private = path.begins_with(PRIVATE_FOLDER)
	return warband


## A warband from parsed data, or null with the reasons (naming `source`) in `errors`.
static func parse(
	p_id: StringName, data: Dictionary, units: UnitCatalog, items: ItemCatalog, source: String, errors: PackedStringArray
) -> Warband:
	var warband: Warband = Warband.new()
	warband.id = p_id
	warband.name = String(data.get("name", ""))
	if warband.name == "":
		errors.append("%s: a warband needs a \"name\"." % source)
		return null
	var models: Variant = data.get("models")
	if not models is Array or (models as Array).is_empty():
		errors.append("%s: a warband needs a \"models\" list with at least one model." % source)
		return null
	var failed: bool = false
	for i: int in (models as Array).size():
		var raw: Variant = models[i]
		var where: String = "%s, model %d" % [source, i + 1]
		if not raw is Dictionary:
			errors.append("%s: must be an object with \"unit\" and \"items\"." % where)
			failed = true
			continue
		var model: Dictionary = raw
		var refused: bool = false
		for key: String in ["at", "player", "profile", "base", "weapons", "equipment", "keywords"]:
			if model.has(key):
				errors.append("%s has \"%s\": a warband model is a unit and its items only." % [where, key])
				refused = true
		if refused:
			failed = true
			continue
		if not model.has("unit"):
			errors.append("%s has no \"unit\"." % where)
			failed = true
			continue
		var entry: Entry = Entry.new()
		entry.unit_id = StringName(String(model["unit"]))
		entry.name = String(model.get("name", ""))
		var raw_items: Variant = model.get("items", [])
		if not raw_items is Array:
			errors.append("%s: \"items\" must be a list of item ids." % where)
			failed = true
			continue
		for item: Variant in raw_items:
			entry.items.append(StringName(String(item)))
		var unit: Unit = units.get_unit(entry.unit_id)
		if unit == null:
			errors.append("%s: unknown unit '%s'." % [where, entry.unit_id])
			failed = true
			continue
		var loadout: String = unit.loadout_error(entry.items, items, _faction_costs(data))
		if loadout != "":
			errors.append("%s (%s): %s" % [where, unit.name, loadout])
			failed = true
			continue
		warband.entries.append(entry)
	if failed:
		return null
	if data.has("faction"):
		warband.faction = Faction.find(StringName(String(data["faction"])), errors)
		if warband.faction == null:
			return null
		var error: String = warband.faction.warband_error(warband.entries, units, items)
		if error != "":
			errors.append("%s: %s" % [source, error])
			return null
	return warband


## The item costs of the warband's faction, if it names one (for max_cost rules).
static func _faction_costs(data: Dictionary) -> Dictionary:
	if not data.has("faction"):
		return {}
	var faction: Faction = Faction.find(StringName(String(data["faction"])), PackedStringArray())
	return faction.costs() if faction != null else {}


func size() -> int:
	return entries.size()


## "Drill Trooper (Bolt Carbine, Hook Blade)" for entry `index`.
func entry_text(index: int, units: UnitCatalog, items: ItemCatalog) -> String:
	var entry: Entry = entries[index]
	var unit: Unit = units.get_unit(entry.unit_id)
	var names: PackedStringArray = PackedStringArray()
	for item_id: StringName in entry.items:
		var item: Weapon = items.get_item(item_id)
		names.append(item.name if item != null else String(item_id))
	var title: String = entry.name if entry.name != "" else (unit.name if unit != null else String(entry.unit_id))
	return "%s (%s)" % [title, ", ".join(names)] if not names.is_empty() else title


## The warband as the plain data of its file (brief 015: sent to the host in
## the lobby, kept in saves): parse() reads it back.
func to_data() -> Dictionary:
	var models: Array = []
	for entry: Entry in entries:
		var model: Dictionary = {"unit": String(entry.unit_id), "items": DataReader.names(entry.items)}
		if entry.name != "":
			model["name"] = entry.name
		models.append(model)
	var data: Dictionary = {"name": name, "models": models}
	if faction != null:
		data["faction"] = String(faction.id)
	return data

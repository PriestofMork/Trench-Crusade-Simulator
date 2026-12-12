class_name Warband
extends RefCounted
## A warband (ruling 1 of brief 012): a data file with a name and a list of
## models, each a unit id plus the item ids it takes (the brief 011 format of
## a table model, without a position or player). Public invented examples are
## in data/warbands/; real ones may be in data/private/warbands/ (gitignored),
## and the builder of an exported game saves in user://warbands/ (brief 022).
##
## Format: {"name": "...", "faction": "new_antioch",
##          "budget": {"ducats": 700, "glory": 0},
##          "models": [{"unit": "drill_trooper", "items": ["bolt_carbine",
##          "hook_blade"], "name": "..."}, ...]}. The model "name" is optional.
## Brief 013: an optional "faction" (a Faction id) checks the warband against
## that faction's roster and armoury; brief 022: the "budget" (700 ducats and 0
## glory when not given) as well. WarbandCheck does the checking.
## Brief 023: an optional "fireteams": [[i, j], ...] (model indices, from 0;
## Fireteams) and, per model, optional "upgrades": ["trench_mole"] (an
## ability of its unit offers each; Ability.upgrade_id()).
## Brief 024: per model, optional "ammunition": {"incendiary_ammunition":
## "pistol_revolver"} (which weapon each ammunition goes on; Ammunition).

const FOLDER: String = "res://data/warbands"
const PRIVATE_FOLDER: String = "res://data/private/warbands"
const USER_FOLDER: String = "user://warbands"


## One model of the warband.
class Entry:
	extends RefCounted
	var unit_id: StringName
	var items: Array[StringName] = []
	var name: String = ""
	## Upgrades bought for it (brief 023: "trench_mole").
	var upgrades: Array[StringName] = []
	## Brief 024: the weapon each ammunition it carries goes on (ammunition
	## item id -> weapon item id; Ammunition).
	var ammunition: Dictionary = {}


var id: StringName = &""
var name: String = ""
var description: String = ""
var path: String = ""
## Whether it came from data/private/ or user://.
var private: bool = false
var entries: Array[Entry] = []
## Fireteams (brief 023): pairs of model indices.
var fireteams: Array[Vector2i] = []
## The faction it was checked against, or null.
var faction: Faction = null
var budget_ducats: int = WarbandCheck.DEFAULT_DUCATS
var budget_glory: int = WarbandCheck.DEFAULT_GLORY
## What WarbandCheck found wrong when it was read (only a lenient read keeps
## a warband with problems: the builder's).
var problems: PackedStringArray = PackedStringArray()


## The warband files there are: public ones first, then private ones, then
## the ones saved in user:// (when those folders exist), each sorted by file name.
static func files(folder: String = FOLDER, private_folder: String = PRIVATE_FOLDER, user_folder: String = USER_FOLDER) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for each: String in [folder, private_folder, user_folder]:
		if each == "" or not DirAccess.dir_exists_absolute(each):
			continue
		var names: PackedStringArray = DirAccess.get_files_at(each)
		names.sort()
		for file: String in names:
			if file.get_extension() == "json":
				result.append(each.path_join(file))
	return result


## The warband in `path`, or null with the reasons in `errors`. `strict`: see parse().
static func load_file(path: String, units: UnitCatalog, items: ItemCatalog, errors: PackedStringArray, strict: bool = true) -> Warband:
	if not FileAccess.file_exists(path):
		errors.append("%s: no such warband file." % path)
		return null
	var parsed: Variant = DataFile.read_object(path, errors)
	if parsed == null:
		return null
	var warband: Warband = parse(StringName(path.get_file().get_basename()), parsed, units, items, path, errors, strict)
	if warband != null:
		warband.path = path
		warband.private = path.begins_with(PRIVATE_FOLDER) or path.begins_with(USER_FOLDER)
	return warband


## A warband from parsed data, or null with the reasons (naming `source`) in
## `errors`. A file that cannot be read as a warband is always refused.
## `strict` (a match, a joiner's warband): one WarbandCheck finds anything
## wrong with is refused too, with its reasons; otherwise (the builder) it is
## kept, with them in `problems`.
static func parse(
	p_id: StringName, data: Dictionary, units: UnitCatalog, items: ItemCatalog, source: String, errors: PackedStringArray,
	strict: bool = true
) -> Warband:
	var warband: Warband = Warband.new()
	warband.id = p_id
	warband.name = String(data.get("name", ""))
	warband.description = String(data.get("description", ""))
	if warband.name == "":
		errors.append("%s: a warband needs a \"name\"." % source)
		return null
	var models: Variant = data.get("models")
	if not models is Array:
		errors.append("%s: a warband needs a \"models\" list with at least one model." % source)
		return null
	if data.has("budget"):
		var budget: Variant = data["budget"]
		if not budget is Dictionary or not _is_count(budget.get("ducats", 0)) or not _is_count(budget.get("glory", 0)):
			errors.append("%s: \"budget\" must be {\"ducats\": n, \"glory\": n}, whole numbers of 0 or more." % source)
			return null
		warband.budget_ducats = int(budget.get("ducats", WarbandCheck.DEFAULT_DUCATS))
		warband.budget_glory = int(budget.get("glory", WarbandCheck.DEFAULT_GLORY))
	if data.has("faction"):
		warband.faction = Faction.find(StringName(String(data["faction"])), errors)
		if warband.faction == null:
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
		var raw_upgrades: Variant = model.get("upgrades", [])
		if not raw_upgrades is Array:
			errors.append("%s: \"upgrades\" must be a list of upgrade ids." % where)
			failed = true
			continue
		for upgrade: Variant in raw_upgrades:
			entry.upgrades.append(StringName(String(upgrade)))
		var raw_ammo: Variant = model.get("ammunition", {})
		if not raw_ammo is Dictionary:
			errors.append("%s: \"ammunition\" must map ammunition item ids to weapon item ids." % where)
			failed = true
			continue
		for key: Variant in raw_ammo:
			entry.ammunition[StringName(String(key))] = StringName(String(raw_ammo[key]))
		if units.get_unit(entry.unit_id) == null:
			errors.append("%s: unknown unit '%s'." % [where, entry.unit_id])
			failed = true
			continue
		warband.entries.append(entry)
	if failed:
		return null
	var raw_teams: Variant = data.get("fireteams", [])
	if not raw_teams is Array:
		errors.append("%s: \"fireteams\" must be a list of [i, j] model index pairs." % source)
		return null
	for raw_pair: Variant in raw_teams:
		if not raw_pair is Array or (raw_pair as Array).size() != 2 or not _is_count(raw_pair[0]) or not _is_count(raw_pair[1]):
			errors.append("%s: a Fireteam must be [i, j], two model indices from 0." % source)
			return null
		warband.fireteams.append(Vector2i(int(raw_pair[0]), int(raw_pair[1])))
	var check: WarbandCheck = WarbandCheck.run(warband, units, items)
	warband.problems = check.all_problems(warband.labels(units))
	if strict and not warband.problems.is_empty():
		errors.append("%s is not a legal warband: %s" % [source, " ".join(warband.problems)])
		return null
	return warband


static func _is_count(value: Variant) -> bool:
	return (value is int or value is float) and float(value) >= 0.0 and float(value) == floorf(float(value))


## The models as WarbandCheck.all_problems() names them: "Model 3 (Yeoman)",
## or with its own name, "Model 3 (Hale, Yeoman)".
func labels(units: UnitCatalog) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for i: int in entries.size():
		var unit: Unit = units.get_unit(entries[i].unit_id)
		var unit_name: String = unit.name if unit != null else String(entries[i].unit_id)
		var shown: String = "%s, %s" % [entries[i].name, unit_name] if entries[i].name != "" else unit_name
		result.append("Model %d (%s)" % [i + 1, shown])
	return result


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
		if not entry.upgrades.is_empty():
			model["upgrades"] = DataReader.names(entry.upgrades)
		if not entry.ammunition.is_empty():
			var loads: Dictionary = {}
			for key: Variant in entry.ammunition:
				loads[String(key)] = String(entry.ammunition[key])
			model["ammunition"] = loads
		models.append(model)
	var data: Dictionary = {"name": name}
	if description != "":
		data["description"] = description
	if faction != null:
		data["faction"] = String(faction.id)
	data["budget"] = {"ducats": budget_ducats, "glory": budget_glory}
	data["models"] = models
	if not fireteams.is_empty():
		data["fireteams"] = fireteams.map(func(pair: Vector2i) -> Array: return [pair.x, pair.y])
	return data


## Writes to_data() to `p_path` (its folder is made if needed); "" or the reason.
func save(p_path: String) -> String:
	var folder: String = p_path.get_base_dir()
	if not DirAccess.dir_exists_absolute(folder):
		var made: Error = DirAccess.make_dir_recursive_absolute(folder)
		if made != OK:
			return "Could not make the folder %s (%s)." % [folder, error_string(made)]
	var file: FileAccess = FileAccess.open(p_path, FileAccess.WRITE)
	if file == null:
		return "Could not write %s (%s)." % [p_path, error_string(FileAccess.get_open_error())]
	file.store_string(JSON.stringify(to_data(), "\t", false) + "\n")
	file.close()
	path = p_path
	return ""

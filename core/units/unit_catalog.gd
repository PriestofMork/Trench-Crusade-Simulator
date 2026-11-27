class_name UnitCatalog
extends RefCounted
## Every unit the game knows, by id: one JSON file per unit in data/units/
## (invented examples, public) and, when that folder exists, in
## data/private/units/ (the real units; gitignored). The file name is the id;
## the same id in both folders is refused. standard() reads the folders once,
## with the tag overrides (TagOverrides, brief 013b) applied to each file.

const FOLDER: String = "res://data/units"
const PRIVATE_FOLDER: String = "res://data/private/units"

static var _standard: UnitCatalog = null

var _units: Dictionary[StringName, Unit] = {}
## The ids that came from a private folder.
var _private: Dictionary[StringName, bool] = {}
## Why files were refused when the catalog was read (empty if all were fine).
var errors: PackedStringArray = PackedStringArray()
## Applied to each file's tags before it is read (null: none).
var overrides: TagOverrides = null


func get_unit(id: StringName) -> Unit:
	return _units.get(id)


func has(id: StringName) -> bool:
	return _units.has(id)


## Whether unit `id` came from private data.
func is_private(id: StringName) -> bool:
	return _private.has(id)


func add(unit: Unit, private: bool = false) -> void:
	_units[unit.id] = unit
	if private:
		_private[unit.id] = true


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_units.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result


## The units of data/units/ and data/private/units/ (read once; never
## changed by callers), checked against the standard items.
static func standard() -> UnitCatalog:
	if _standard == null:
		_standard = from_folders(FOLDER, PRIVATE_FOLDER, ItemCatalog.standard(), TagOverrides.standard())
		for error: String in _standard.errors:
			push_error("UnitCatalog: %s" % error)
	return _standard


## The units in `folder` (which must hold some) and in `private_folder` if
## it exists (missing is fine: a fresh clone has none).
static func from_folders(folder: String, private_folder: String, items: ItemCatalog, p_overrides: TagOverrides = null) -> UnitCatalog:
	var catalog: UnitCatalog = UnitCatalog.new()
	catalog.overrides = p_overrides
	if DirAccess.get_files_at(folder).is_empty():
		catalog.errors.append("no unit files in %s" % folder)
	catalog._read(folder, items, false)
	if private_folder != "" and DirAccess.dir_exists_absolute(private_folder):
		catalog._read(private_folder, items, true)
	catalog._check_overrides()
	return catalog


func _read(folder: String, items: ItemCatalog, private: bool) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() != "json":
			continue
		var path: String = folder.path_join(file)
		var id: StringName = StringName(file.get_basename())
		if has(id):
			errors.append("%s: unit id '%s' is already taken." % [path, id])
			continue
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary:
			errors.append("%s is not a JSON object" % path)
			continue
		if overrides != null and overrides.ids(TagOverrides.UNITS).has(String(id)):
			parsed["tags"] = overrides.apply(TagOverrides.UNITS, id, parsed.get("tags", []), errors)
		var unit: Unit = Unit.parse(id, parsed, items, path, errors)
		if unit != null:
			add(unit, private)


## An override naming an id that no file has is reported.
func _check_overrides() -> void:
	if overrides == null:
		return
	for id: String in overrides.ids(TagOverrides.UNITS):
		if not has(StringName(id)):
			errors.append("overrides: no %s '%s' to change." % [TagOverrides.UNITS, id])

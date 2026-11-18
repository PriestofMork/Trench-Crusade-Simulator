class_name WeaponCatalog
extends RefCounted
## Every weapon the game knows, by id: one JSON file per weapon in
## data/weapons/ (the file name is the id). standard() reads the folder once.

const FOLDER: String = "res://data/weapons"

static var _standard: WeaponCatalog = null

var _weapons: Dictionary[StringName, Weapon] = {}
## Why files were refused when the catalog was read (empty if all were fine).
var errors: PackedStringArray = PackedStringArray()


## The weapon with this id, or null.
func get_weapon(id: StringName) -> Weapon:
	return _weapons.get(id)


func has(id: StringName) -> bool:
	return _weapons.has(id)


func add(weapon: Weapon) -> void:
	_weapons[weapon.id] = weapon


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_weapons.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result


## The weapons in data/weapons/ (read once; never changed by callers).
static func standard() -> WeaponCatalog:
	if _standard == null:
		_standard = from_folder(FOLDER)
		for error: String in _standard.errors:
			push_error("WeaponCatalog: %s" % error)
	return _standard


static func from_folder(folder: String) -> WeaponCatalog:
	var catalog: WeaponCatalog = WeaponCatalog.new()
	var files: PackedStringArray = DirAccess.get_files_at(folder)
	if files.is_empty():
		catalog.errors.append("no weapon files in %s" % folder)
	for file: String in files:
		if file.get_extension() != "json":
			continue
		var path: String = folder.path_join(file)
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not parsed is Dictionary:
			catalog.errors.append("%s is not a JSON object" % path)
			continue
		var weapon: Weapon = Weapon.parse(StringName(file.get_basename()), parsed, path, catalog.errors)
		if weapon != null:
			catalog.add(weapon)
	return catalog

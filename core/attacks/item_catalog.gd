class_name ItemCatalog
extends RefCounted
## Every item the game knows (weapons, grenades, armour, shields and other
## equipment; ruling 3 of brief 011), by id: one JSON file per item in
## data/items/ (invented examples, public) and, when that folder exists, in
## data/private/items/ (the real items; gitignored). The file name is the id;
## the same id in both folders is refused. standard() reads the folders once,
## with the tag overrides (TagOverrides, brief 013b) applied to each file.

const FOLDER: String = "res://data/items"
const PRIVATE_FOLDER: String = "res://data/private/items"

static var _standard: ItemCatalog = null

var _items: Dictionary[StringName, Weapon] = {}
var _private: Dictionary[StringName, bool] = {}
## Why files were refused when the catalog was read (empty if all were fine).
var errors: PackedStringArray = PackedStringArray()
## Applied to each file's tags before it is read (null: none).
var overrides: TagOverrides = null


## Items the rules make themselves, not data (brief 023: the Shovel used as
## a two-handed melee weapon, DugInAbility), by id.
static var _built_in: Dictionary[StringName, Weapon] = {}


## The item with this id, or null.
func get_item(id: StringName) -> Weapon:
	var item: Weapon = _items.get(id)
	if item == null:
		item = _built_in.get(id)
	if item == null and String(id).contains(Ammunition.SEPARATOR):
		# Brief 024: a weapon loaded with ammunition, made on demand.
		item = Ammunition.loaded(self, id)
	return item


func has(id: StringName) -> bool:
	return _items.has(id) or _built_in.has(id) or (String(id).contains(Ammunition.SEPARATOR) and get_item(id) != null)


## Adds an item the rules make themselves (shared by every catalog).
static func add_rules_item(item: Weapon) -> void:
	_built_in[item.id] = item


## Whether item `id` is one the rules made (it takes no hand: it is used
## instead of the model's other weapons).
static func is_rules_item(id: StringName) -> bool:
	return _built_in.has(id)


## Whether item `id` came from private data.
func is_private(id: StringName) -> bool:
	return _private.has(id)


func add(item: Weapon, private: bool = false) -> void:
	_items[item.id] = item
	if private:
		_private[item.id] = true


func ids() -> Array[StringName]:
	var result: Array[StringName] = []
	result.assign(_items.keys())
	result.sort_custom(func(x: StringName, y: StringName) -> bool: return String(x) < String(y))
	return result


## The items of data/items/ and data/private/items/ (read once; never
## changed by callers).
static func standard() -> ItemCatalog:
	if _standard == null:
		_standard = from_folders(FOLDER, PRIVATE_FOLDER, TagOverrides.standard())
		for error: String in _standard.errors:
			push_error("ItemCatalog: %s" % error)
	return _standard


## The items in `folder` (which must hold some) and in `private_folder` if
## it exists (missing is fine: a fresh clone has none).
static func from_folders(folder: String, private_folder: String = "", p_overrides: TagOverrides = null) -> ItemCatalog:
	var catalog: ItemCatalog = ItemCatalog.new()
	catalog.overrides = p_overrides
	if DirAccess.get_files_at(folder).is_empty():
		catalog.errors.append("no item files in %s" % folder)
	catalog._read(folder, false)
	if private_folder != "" and DirAccess.dir_exists_absolute(private_folder):
		catalog._read(private_folder, true)
	catalog._check_overrides()
	return catalog


## The items in one folder only.
static func from_folder(folder: String) -> ItemCatalog:
	return from_folders(folder)


func _read(folder: String, private: bool) -> void:
	for file: String in DirAccess.get_files_at(folder):
		if file.get_extension() != "json":
			continue
		var path: String = folder.path_join(file)
		var id: StringName = StringName(file.get_basename())
		if has(id):
			errors.append("%s: item id '%s' is already taken." % [path, id])
			continue
		var parsed: Variant = DataFile.read_object(path, errors)
		if parsed == null:
			continue
		if overrides != null and (parsed as Dictionary).has("tags"):
			parsed["tags"] = overrides.apply(TagOverrides.ITEMS, id, parsed["tags"], errors)
		var item: Weapon = Weapon.parse(id, parsed, path, errors)
		if item != null:
			add(item, private)


## An override naming an id that no file has is reported.
func _check_overrides() -> void:
	if overrides == null:
		return
	for id: String in overrides.ids(TagOverrides.ITEMS):
		if not has(StringName(id)):
			errors.append("overrides: no %s '%s' to change." % [TagOverrides.ITEMS, id])

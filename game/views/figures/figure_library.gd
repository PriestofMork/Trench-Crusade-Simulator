class_name FigureLibrary
extends RefCounted
## Brief 020: the setup scenes of the miniatures, by unit and item id, read
## from one private mapping file. With no file, id or scene the paths are "":
## the model is drawn as its cylinder, the item not at all.
##
##   {"folder": "res://assets/glbModels/setup/",
##    "units": {"yeoman": {"plain": "Yeoman.tscn", "2h-melee": "Yeoman-2h-melee.tscn"},
##              "captain": {"plain": "Captain.tscn",
##                          "with": {"big_armour": {"plain": "Captain-Armour.tscn"}}}},
##    "items": {"rifle": "Rifle.tscn", "bayonet": {"scene": "Knife.tscn", "carry": "Hip"}}}
##
## A unit may have any number of poses, under free names (brief 020c); the
## order they are listed in breaks ties when choosing one (GripFitting).
## "with": the poses used instead while the unit carries that item. "carry":
## "Hip" hangs a two-handed item there rather than on the back. "kind": the
## item's kind for placements (FigureChoice.KINDS) when its tags do not say
## it ("polearm").
##
## Brief 020d: rigged figures, which replace a unit's poses (unless a "with"
## item picks other poses):
##   "rigged": {"folder": "res://assets/glbModels/rigged/", "stances": "stances.glb",
##              "units": {"lieutenant": "Lieutenant.glb"}}
##
## Faction versions of shared items: a faction's units draw its own scene
## for an item id both factions have (for_unit()):
##   "factions": {"heretic_legion": {"units": ["heretic_trooper", ...],
##                                   "items": {"trench_shield": "HL-Trench-Shield.tscn"}}}

const FILE: String = "res://data/private/models.json"

static var _standard: FigureLibrary = null

var _folder: String = ""
var _units: Dictionary = {}
var _items: Dictionary = {}
var _rigged: Dictionary = {}
var _factions: Dictionary = {}
## The faction this library is the view of ("" none: every faction's
## shared items as the plain mapping has them).
var faction: String = ""
var _views: Dictionary[String, FigureLibrary] = {}
const ALL_VERSIONS: String = "*"
## Between a faction and an item id in a version id (all_versions()).
const VERSION: String = "/"


func _init(data: Dictionary = {}) -> void:
	_folder = String(data.get("folder", ""))
	_units = data.get("units", {})
	_items = data.get("items", {})
	_rigged = data.get("rigged", {})
	_factions = data.get("factions", {})


## The library with every version of every item (the fitting room: any
## weapon on any model): a faction's own versions as "<faction>/<item id>".
func all_versions() -> FigureLibrary:
	if not _views.has(ALL_VERSIONS):
		var view: FigureLibrary = FigureLibrary.new()
		view._folder = _folder
		view._units = _units
		view._rigged = _rigged
		view._items = _items.duplicate()
		for name_: String in _factions:
			var items: Dictionary = (_factions[name_] as Dictionary).get("items", {})
			for id: String in items:
				view._items[name_ + VERSION + id] = items[id]
		view.faction = ALL_VERSIONS
		_views[ALL_VERSIONS] = view
	return _views[ALL_VERSIONS]


## The item id a version id stands for ("heretic_legion/trench_shield": trench_shield).
static func base_id(id: StringName) -> StringName:
	var text: String = String(id)
	return StringName(text.get_slice(VERSION, 1)) if text.contains(VERSION) else id


## The faction a version id names, or "".
static func version_of(id: StringName) -> String:
	var text: String = String(id)
	return text.get_slice(VERSION, 0) if text.contains(VERSION) else ""


## The library as `unit_id`'s faction sees it: its own versions of shared
## items in place of the plain ones. Itself if the unit has no faction here.
func for_unit(unit_id: StringName) -> FigureLibrary:
	for name_: String in _factions:
		var entry: Dictionary = _factions[name_]
		if not (entry.get("units", []) as Array).has(String(unit_id)):
			continue
		if name_ == faction:
			return self
		if not _views.has(name_):
			var view: FigureLibrary = FigureLibrary.new()
			view._folder = _folder
			view._units = _units
			view._rigged = _rigged
			view._factions = _factions
			view._items = _items.duplicate()
			view._items.merge(entry.get("items", {}), true)
			view.faction = name_
			_views[name_] = view
		return _views[name_]
	return self


## The library of the mapping file (read once; empty if there is none).
static func standard() -> FigureLibrary:
	if _standard == null:
		var data: Variant = null
		if FileAccess.file_exists(FILE):
			var errors: PackedStringArray = PackedStringArray()
			data = DataFile.read_object(FILE, errors)
			for error: String in errors:
				push_error("FigureLibrary: %s" % error)
		_standard = FigureLibrary.new(data if data is Dictionary else {})
	return _standard


## The figure's scene for a unit in `pose` (else in the plain pose, else
## its first), or "".
func figure_path(unit_id: StringName, pose: String, item_ids: Array[StringName]) -> String:
	var group: Dictionary = _group(unit_id, item_ids)
	for wanted: String in [pose, FigureChoice.PLAIN]:
		var path: String = _existing(String(group.get(wanted, "")))
		if path != "":
			return path
	var all: Array[String] = pose_paths(unit_id, item_ids)
	return all[0] if not all.is_empty() else ""


## The scenes of every pose the unit has while carrying `item_ids` (the
## "with" group of an item it carries, else its own), in the listed order.
func pose_paths(unit_id: StringName, item_ids: Array[StringName]) -> Array[String]:
	return _paths_of(_group(unit_id, item_ids))


## The rigged figure's scene for the unit (brief 020d), or "" if it has
## none here or carries an item that picks other poses ("with").
func rig_path(unit_id: StringName, item_ids: Array[StringName] = []) -> String:
	var file: String = String(_rigged.get("units", {}).get(String(unit_id), ""))
	if file == "":
		return ""
	var with: Dictionary = _units.get(String(unit_id), {}).get("with", {})
	for item_id: String in with:
		if item_ids.has(StringName(item_id)):
			return ""
	var path: String = String(_rigged.get("folder", "")).path_join(file)
	return path if ResourceLoader.exists(path) else ""


## The stance library's scene (brief 020d), or "".
func stances_path() -> String:
	var file: String = String(_rigged.get("stances", ""))
	if file == "":
		return ""
	var path: String = String(_rigged.get("folder", "")).path_join(file)
	return path if ResourceLoader.exists(path) else ""


## The hand-pose library's scene ("hand_<pose>" animations), or "".
func hand_poses_path() -> String:
	var file: String = String(_rigged.get("hands", ""))
	if file == "":
		return ""
	var path: String = String(_rigged.get("folder", "")).path_join(file)
	return path if ResourceLoader.exists(path) else ""


## The stance and hand-pose libraries together (RigPosing.stances()).
func pose_library() -> Dictionary:
	var result: Dictionary = RigPosing.stances(stances_path()).duplicate()
	result.merge(RigPosing.stances(hand_poses_path()))
	return result


## The units with a rigged figure.
func rigged_unit_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in _rigged.get("units", {}):
		result.append(StringName(id))
	return result


## The weapon's marks key (its scene's name), or "".
func weapon_key(item_id: StringName) -> String:
	var path: String = item_path(item_id)
	return key_of(path) if path != "" else ""


func _group(unit_id: StringName, item_ids: Array[StringName]) -> Dictionary:
	var poses: Dictionary = _units.get(String(unit_id), {})
	var with: Dictionary = poses.get("with", {})
	for item_id: String in with:
		if item_ids.has(StringName(item_id)):
			return with[item_id]
	return poses


func _paths_of(group: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for pose: String in group:
		if pose == "with":
			continue
		var path: String = _existing(String(group[pose]))
		if path != "":
			result.append(path)
	return result


## The item's scene, or "".
func item_path(item_id: StringName) -> String:
	var entry: Variant = _items.get(String(item_id), "")
	if entry is Dictionary:
		entry = (entry as Dictionary).get("scene", "")
	return _existing(String(entry))


## Whether the item hangs at the hip whatever its size.
func carried_on_hip(item_id: StringName) -> bool:
	var entry: Variant = _items.get(String(item_id), "")
	return entry is Dictionary and String((entry as Dictionary).get("carry", "")) == FigureChoice.HIP


## The item's kind as the mapping file names it, or "".
func item_kind(item_id: StringName) -> String:
	var entry: Variant = _items.get(String(item_id), "")
	return String((entry as Dictionary).get("kind", "")) if entry is Dictionary else ""


## The PoseCategory whose weapon the item rides on ("attach": a bayonet on
## a two-handed ranged weapon), or "" (brief 020e).
func item_attach(item_id: StringName) -> String:
	var entry: Variant = _items.get(String(item_id), "")
	return String((entry as Dictionary).get("attach", "")) if entry is Dictionary else ""


## Whether the item is a pair, one in each hand (models.json "pair": the
## Tartarus Claws): held, the left hand holds its twin, mirrored.
func item_pair(item_id: StringName) -> bool:
	var entry: Variant = _items.get(String(item_id), "")
	return entry is Dictionary and (entry as Dictionary).get("pair", false) == true


## The axis of the item's scene it is mirrored along when held in the left
## hand (its side to side): models.json "mirror": "x", "y" or "z" (default
## "x"); false: not mirrored (zero).
func item_mirror_axis(item_id: StringName) -> Vector3:
	var entry: Variant = _items.get(String(item_id), "")
	var named: Variant = (entry as Dictionary).get("mirror", "x") if entry is Dictionary else "x"
	match named:
		"y":
			return Vector3.UP
		"z":
			return Vector3.BACK
		false:
			return Vector3.ZERO
	return Vector3.RIGHT


## The PoseCategory the mapping file names for the item ("pose"), or "" (brief 020e).
func item_pose(item_id: StringName) -> String:
	var entry: Variant = _items.get(String(item_id), "")
	return String((entry as Dictionary).get("pose", "")) if entry is Dictionary else ""


## The units with a figure.
func unit_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in _units:
		result.append(StringName(id))
	return result


## The items with a scene.
func item_ids() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: String in _items:
		if item_path(StringName(id)) != "":
			result.append(StringName(id))
	return result


## Every figure pose there is: {"key": its fits key, "unit", "pose",
## "with": the item that selects it or "", "path"}.
func figures() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for unit_id: String in _units:
		var poses: Dictionary = _units[unit_id]
		var groups: Array = [["", poses]]
		var with: Dictionary = poses.get("with", {})
		for item_id: String in with:
			groups.append([item_id, with[item_id]])
		for group: Array in groups:
			for pose: String in group[1]:
				if pose == "with":
					continue
				var path: String = _existing(String((group[1] as Dictionary)[pose]))
				if path != "":
					result.append({"key": key_of(path), "unit": unit_id, "pose": pose, "with": group[0], "path": path})
	return result


## A figure's key in FigureFits: its scene's file name without extension.
static func key_of(path: String) -> String:
	return path.get_file().get_basename()


func _existing(file: String) -> String:
	if file == "" or not ResourceLoader.exists(_folder.path_join(file)):
		return ""
	return _folder.path_join(file)

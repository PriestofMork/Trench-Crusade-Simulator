class_name RulesHash
extends RefCounted
## A hash of every rules data file (ruling 5 of brief 015): core rules,
## items, units, factions, tag overrides, scenarios, the tables, and (brief
## 016, ruling 7) the maps and every kit piece's kit.json, public and
## private. Both games send theirs in the lobby; the host refuses the
## game on a mismatch and both see which files differ. Warbands are not in
## it: each side sends its own.

const FOLDERS: Array[String] = [
	"res://data/rules", "res://data/items", "res://data/units", "res://data/factions", "res://data/scenarios", "res://data/scenarios/random",
	"res://data/tables", "res://data/maps", "res://data/private/maps", "res://data/private/items", "res://data/private/units", "res://data/private/factions",
]
const FILES: Array[String] = ["res://data/overrides.json", "res://data/private/overrides.json"]


## Path (without "res://data/") -> SHA-256 of the file, for every rules file there is.
static func files() -> Dictionary:
	var result: Dictionary = {}
	for folder: String in FOLDERS:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		for file: String in DirAccess.get_files_at(folder):
			if file.get_extension() == "json":
				_add(result, folder.path_join(file))
	for path: String in FILES:
		if FileAccess.file_exists(path):
			_add(result, path)
	for path: String in KitPiece.files():
		_add(result, path)
	return result


## Data files by their path under data/; kit files by theirs under the project.
static func _add(result: Dictionary, path: String) -> void:
	var key: String = path.trim_prefix("res://data/") if path.begins_with("res://data/") else path.trim_prefix("res://")
	result[key] = FileAccess.get_sha256(path)


## The files that differ between two such lists (missing on one side, or
## not the same), sorted.
static func differences(ours: Dictionary, theirs: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for path: Variant in ours:
		if not theirs.has(path):
			result.append("%s (only on the host)" % path)
		elif str(theirs[path]) != str(ours[path]):
			result.append("%s (differs)" % path)
	for path: Variant in theirs:
		if not ours.has(path):
			result.append("%s (only on the joining computer)" % str(path).left(100))
	result.sort()
	return result

class_name KitPiece
extends RefCounted
## A kit piece (brief 016, ruling 2): a reusable piece of terrain set up once
## as a folder assets/kit/<id>/ (public: own or free assets) or
## assets/private/kit/<id>/ (private, gitignored) holding its Godot scene
## <id>.tscn (the visual model with its collision blocks as child nodes) and
## kit.json, which the map editor exports from that scene.
##
## kit.json: {"format": 1, "id", "name", "blocks": [MapBlock entries in the
## piece's own coordinates: x and z from its origin, "base" above it]}.
## The game reads only kit.json for the rules; the visual is the scene in the
## same local folder, found by id (ruling 7), never by a path from a file.

const FORMAT: int = 1
const PUBLIC_FOLDER: String = "res://assets/kit"
const PRIVATE_FOLDER: String = "res://assets/private/kit"
const FILE: String = "kit.json"
const MAX_BLOCKS: int = 256

var id: StringName = &""
var name: String = ""
## Whether it lives in assets/private/kit/ (a map using it is private too).
var private: bool = false
## The collision blocks, in the piece's own coordinates (MapBlock entries).
var blocks: Array[Dictionary] = []


## Whether `p_id` can name a kit piece: a plain identifier, never a path.
static func is_valid_id(p_id: String) -> bool:
	return p_id.is_valid_ascii_identifier() and p_id.length() <= 64


## The folder of kit piece `p_id` (public first), or "" when there is none.
static func folder_of(p_id: String) -> String:
	if not is_valid_id(p_id):
		return ""
	for root: String in [PUBLIC_FOLDER, PRIVATE_FOLDER]:
		var folder: String = root.path_join(p_id)
		if DirAccess.dir_exists_absolute(folder):
			return folder
	return ""


## The ids of every kit piece folder that has a scene, sorted (public and private).
static func ids() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for root: String in [PUBLIC_FOLDER, PRIVATE_FOLDER]:
		if not DirAccess.dir_exists_absolute(root):
			continue
		for folder: String in DirAccess.get_directories_at(root):
			if is_valid_id(folder) and not result.has(folder) and ResourceLoader.exists(root.path_join(folder).path_join("%s.tscn" % folder)):
				result.append(folder)
	result.sort()
	return result


## The visual scene of kit piece `p_id` (in its local folder), or "".
static func scene_path(p_id: String) -> String:
	var folder: String = folder_of(p_id)
	return folder.path_join("%s.tscn" % p_id) if folder != "" else ""


## The kit.json of kit piece `p_id`, or "".
static func file_path(p_id: String) -> String:
	var folder: String = folder_of(p_id)
	return folder.path_join(FILE) if folder != "" else ""


## Every kit.json there is (public and private), for the rules-data hash.
static func files() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for root: String in [PUBLIC_FOLDER, PRIVATE_FOLDER]:
		if not DirAccess.dir_exists_absolute(root):
			continue
		for folder: String in DirAccess.get_directories_at(root):
			var path: String = root.path_join(folder).path_join(FILE)
			if FileAccess.file_exists(path):
				result.append(path)
	return result


## Kit piece `p_id` read from its kit.json, or null with the reason.
static func load_by_id(p_id: String, errors: PackedStringArray) -> KitPiece:
	if not is_valid_id(p_id):
		errors.append("'%s' is not a kit piece id." % p_id.left(40))
		return null
	var path: String = file_path(p_id)
	if path == "" or not FileAccess.file_exists(path):
		errors.append("Kit piece '%s' has no %s (open its scene and use Export kit piece)." % [p_id, FILE])
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var piece: KitPiece = parse(StringName(p_id), parsed, path, errors)
	if piece != null:
		piece.private = path.begins_with(PRIVATE_FOLDER)
	return piece


## A kit piece from parsed kit.json data, or null with the reasons.
static func parse(p_id: StringName, data: Variant, source: String, errors: PackedStringArray) -> KitPiece:
	if not data is Dictionary:
		errors.append("%s is not a JSON object." % source)
		return null
	var before: int = errors.size()
	var piece: KitPiece = KitPiece.new()
	piece.id = p_id
	piece.name = String(data.get("name", p_id)).left(MapBlock.MAX_TEXT)
	if String(data.get("id", p_id)) != String(p_id):
		errors.append("%s: its \"id\" is '%s', but its folder is '%s'." % [source, String(data.get("id")).left(40), p_id])
	var raw: Variant = data.get("blocks", [])
	if not raw is Array or (raw as Array).size() > MAX_BLOCKS:
		errors.append("%s: \"blocks\" must be a list of at most %d blocks." % [source, MAX_BLOCKS])
		return null
	for i: int in (raw as Array).size():
		var entry: Dictionary = MapBlock.parse(raw[i], "%s, block %d" % [source, i + 1], errors)
		if not entry.is_empty():
			piece.blocks.append(entry)
	return piece if errors.size() == before else null


## kit.json data for this piece.
func to_data() -> Dictionary:
	var list: Array = []
	for entry: Dictionary in blocks:
		list.append(MapBlock.to_data(entry))
	return {"format": FORMAT, "id": String(id), "name": name, "blocks": list}


## Its collision blocks placed in the world (ruling 2: moved, turned and
## scaled with the piece; brief 017: per-axis scale and a visual tilt). See
## MapBlock.placed() (`below` too).
func placed_blocks(at: Vector3, turn_degrees: float, scale: Vector3 = Vector3.ONE, tilt: Vector2 = Vector2.ZERO, below: bool = false) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in blocks:
		result.append(MapBlock.placed(entry, at, turn_degrees, scale, tilt, below))
	return result


## Whether any of its blocks is a starting box from the TTS importer.
func has_auto_blocks() -> bool:
	for entry: Dictionary in blocks:
		if bool(entry.get("auto", false)):
			return true
	return false

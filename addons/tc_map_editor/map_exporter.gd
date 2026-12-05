@tool
class_name MapExporter
extends RefCounted
## Turns map and kit piece scenes into their JSON (brief 016, ruling 4):
## Export map (data/maps/<map_id>.json, or data/private/maps/ when the map
## places a private kit piece), Export kit piece (kit.json next to the kit
## scene), and Check. Works on the nodes alone, so it runs in the editor and
## from a script.


## The map data of the scene under `root`; problems in `problems`.
static func map_data(root: MapRoot, problems: PackedStringArray) -> Dictionary:
	var pieces: Array = []
	var blocks: Array = []
	_collect(root, root, pieces, blocks, problems)
	var data: Dictionary = {
		"format": GameMap.FORMAT, "name": root.map_name, "table": {"width": root.table_width, "depth": root.table_depth},
		"ground": root.ground, "pieces": pieces, "blocks": blocks,
	}
	var shape: Dictionary = root.shape_data(problems)
	if not shape.is_empty():
		data["shape"] = shape
		data["trench"] = {"seed": root.trench_seed, "duckboards": root.duckboards}
		if root.sheet != null and not root.sheet.runs.is_empty():
			data["trench"]["runs"] = GroundSheet.runs_to_data(root.sheet.runs)
	if root.notes.strip_edges() != "":
		data["notes"] = root.notes.strip_edges()
	return data


static func _collect(node: Node, root: Node, pieces: Array, blocks: Array, problems: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is KitInstance:
			var entry: Dictionary = (child as KitInstance).entry_in(root, problems)
			if not entry.is_empty():
				pieces.append(entry)
		elif child is BlockBox:
			var block: Dictionary = (child as BlockBox).entry_in(root, problems)
			if not block.is_empty():
				blocks.append(block)
		else:
			_collect(child, root, pieces, blocks, problems)


## The map the scene makes, read back through GameMap (so it is exactly
## what the game will load), or null with the problems.
static func map_of(root: MapRoot, problems: PackedStringArray) -> GameMap:
	var data: Dictionary = map_data(root, problems)
	if not root.map_id.is_valid_ascii_identifier():
		problems.append("map_id '%s' must be letters, digits and underscores (it is the file name)." % root.map_id)
	return GameMap.parse(StringName(root.map_id), JSON.parse_string(JSON.stringify(data)), "The map", problems)


## Check (ruling 4): the scene's problems, then the map's (MapCheck),
## against the overlay's scenario or else every scenario.
static func check(root: MapRoot) -> PackedStringArray:
	var problems: PackedStringArray = PackedStringArray()
	var map: GameMap = map_of(root, problems)
	if map == null:
		return problems
	var scenarios: Array[Scenario] = []
	if root.overlay() != null:
		scenarios.append(root.overlay())
	else:
		for path: String in Scenario.files():
			var scenario: Scenario = Scenario.load_file(path, PackedStringArray())
			if scenario != null:
				scenarios.append(scenario)
	problems.append_array(MapCheck.problems(map, scenarios))
	return problems


## Writes the map JSON. Returns the path written, or "" (problems say why).
static func export_map(root: MapRoot, problems: PackedStringArray) -> String:
	var before: int = problems.size()
	var map: GameMap = map_of(root, problems)
	if map == null or problems.size() > before:
		return ""
	var folder: String = GameMap.PRIVATE_FOLDER if map.private else GameMap.PUBLIC_FOLDER
	var other: String = (GameMap.PUBLIC_FOLDER if map.private else GameMap.PRIVATE_FOLDER).path_join("%s.json" % map.id)
	if FileAccess.file_exists(other):
		problems.append("Note: %s also exists; the game lists both." % other)
	return _write(folder.path_join("%s.json" % map.id), map.to_data(), problems)


## The id of the kit piece whose scene is at `scene_path`
## (res://assets/kit/<id>/<id>.tscn or the private kit folder), or "".
static func kit_id_of(scene_path: String) -> String:
	for root: String in [KitPiece.PUBLIC_FOLDER, KitPiece.PRIVATE_FOLDER]:
		if scene_path.get_base_dir().get_base_dir() == root:
			var id: String = scene_path.get_base_dir().get_file()
			if KitPiece.is_valid_id(id) and scene_path.get_file() == "%s.tscn" % id:
				return id
	return ""


## The kit.json data of a kit piece scene (its root and the blocks under it).
static func kit_data(root: Node3D, id: String, problems: PackedStringArray) -> Dictionary:
	var blocks: Array = []
	_collect_blocks(root, root, blocks, problems)
	if blocks.is_empty():
		problems.append("%s has no BlockBox or BlockRamp children: it has no collision." % id)
	var display: String = String(root.get_meta(&"kit_name", "")) if root.has_meta(&"kit_name") else ""
	return {"format": KitPiece.FORMAT, "id": id, "name": display if display != "" else String(root.name).capitalize(), "blocks": blocks}


static func _collect_blocks(node: Node, root: Node, blocks: Array, problems: PackedStringArray) -> void:
	for child: Node in node.get_children():
		if child is KitInstance:
			problems.append("%s: a kit piece cannot hold another kit piece (left out)." % child.name)
		elif child is BlockBox:
			var block: Dictionary = (child as BlockBox).entry_in(root, problems)
			block.erase("group")
			if not block.is_empty():
				blocks.append(block)
		else:
			_collect_blocks(child, root, blocks, problems)


## Writes kit.json next to the kit scene at `scene_path`. Returns the path, or "".
static func export_kit(root: Node3D, scene_path: String, problems: PackedStringArray) -> String:
	var id: String = kit_id_of(scene_path)
	if id == "":
		problems.append("A kit piece scene must be saved as assets/kit/<id>/<id>.tscn (or assets/private/kit/<id>/<id>.tscn); this one is %s." % scene_path)
		return ""
	var data: Dictionary = kit_data(root, id, problems)
	var checked: KitPiece = KitPiece.parse(StringName(id), JSON.parse_string(JSON.stringify(data)), id, problems)
	if checked == null:
		return ""
	return _write(scene_path.get_base_dir().path_join(KitPiece.FILE), checked.to_data(), problems)


static func _write(path: String, data: Dictionary, problems: PackedStringArray) -> String:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		problems.append("Cannot write %s (%s)." % [path, error_string(FileAccess.get_open_error())])
		return ""
	file.store_string(readable(data))
	file.close()
	return path


## JSON with one top-level field per line and one piece or block per line,
## so a map reads (and diffs) well.
static func readable(data: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray()
	var keys: Array = data.keys()
	for k: int in keys.size():
		var value: Variant = data[keys[k]]
		var comma: String = "," if k < keys.size() - 1 else ""
		if value is Array and not (value as Array).is_empty() and (value as Array)[0] is Dictionary:
			var items: PackedStringArray = PackedStringArray()
			for item: Variant in value:
				items.append("\t\t" + JSON.stringify(item))
			lines.append("\t%s: [\n%s\n\t]%s" % [JSON.stringify(keys[k]), ",\n".join(items), comma])
		else:
			lines.append("\t%s: %s%s" % [JSON.stringify(keys[k]), JSON.stringify(value), comma])
	return "{\n%s\n}\n" % "\n".join(lines)

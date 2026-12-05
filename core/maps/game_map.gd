class_name GameMap
extends RefCounted
## A map (brief 016, ruling 1): the table size, the ground texture's name,
## the kit pieces placed on it and the blockout blocks. It is the only thing
## the game loads for a table; it is exported from a map scene by the map
## editor (addons/tc_map_editor/). Objectives and deployment zones are the
## scenario's, not the map's.
##
## data/maps/<id>.json, or data/private/maps/<id>.json when it places private
## kit pieces:
## {"format": 1, "name", "table": {"width", "depth"}, "ground": texture name
##  (a folder of assets/textures/ground/, or "plain"),
##  "pieces": [{"kit": kit piece id, "at": [x, y, z] (y: the floor it stands
##   on, default 0; below 0 the piece's blocks are cut at the tabletop),
##   "turn": degrees about the vertical axis, "scale": uniform (default 1)
##   or [x, y, z] along the piece's own axes (brief 017), "tilt": optional
##   [x, z] degrees, drawn by the visual only (brief 017: the collision stays
##   upright, the box around the tilted blocks), "name": optional label}],
##  "blocks": [MapBlock entries in table coordinates],
##  "shape": optional, the heights of the ground (Ground.to_data(); brief
##   021). With it pieces and blocks may reach below 0 and are not cut,
##  "trench": optional, how its trenches are drawn (brief 021b): {"seed",
##   "duckboards", "runs": optional hand-placed duckboard runs, each a list of
##   [x, z] points (brief 021c)}; the rules never read it,
##  "notes": optional text}
##
## The rules terrain (terrain_entries()) is every placed piece's collision
## blocks in piece order, then the blockout blocks in file order; a game's
## terrain ids follow that order. For objectives, each placed piece is one
## terrain piece, so is each named "group" of blockout blocks, and so is each
## ungrouped block (objective_indices()).

const FORMAT: int = 1
const PUBLIC_FOLDER: String = "res://data/maps"
const PRIVATE_FOLDER: String = "res://data/private/maps"
const PLAIN_GROUND: String = "plain"
const MAX_PIECES: int = 4096
const MAX_BLOCKS: int = 4096
const MAX_NOTES: int = 4000
const MAX_SEED: int = 1000000000
const MIN_SCALE: float = 0.01
const MAX_SCALE: float = 100.0
const KEYS: Array[String] = ["format", "name", "table", "ground", "pieces", "blocks", "notes", "description", "shape", "trench"]
const PIECE_KEYS: Array[String] = ["kit", "at", "turn", "scale", "tilt", "name"]


## One placed kit piece.
class Placement:
	extends RefCounted
	var kit: StringName = &""
	var at: Vector3 = Vector3.ZERO
	var turn: float = 0.0
	## Along the piece's own axes.
	var scale: Vector3 = Vector3.ONE
	## Degrees about x and z (Node3D rotation order YXZ); visual only.
	var tilt: Vector2 = Vector2.ZERO
	var name: String = ""

	## The visual's basis: rotation (tilt and turn) and scale, as a Node3D's.
	func basis() -> Basis:
		var euler: Vector3 = Vector3(deg_to_rad(tilt.x), deg_to_rad(turn), deg_to_rad(tilt.y))
		return Basis.from_euler(euler) * Basis.from_scale(scale)


var id: StringName = &""
var name: String = ""
var path: String = ""
var table_width: float = 48.0
var table_depth: float = 48.0
var ground: String = PLAIN_GROUND
var pieces: Array[Placement] = []
## Blockout blocks, MapBlock entries in table coordinates.
var blocks: Array[Dictionary] = []
var notes: String = ""
## The shaped ground, or null for a flat table.
var shape: Ground = null
## For drawing the trenches: where everything random in them comes from, and
## whether they have duckboards.
var trench_seed: int = 1
var duckboards: bool = true
## Hand-placed duckboard runs, each a line of points on the table (drawing only).
var duckboard_runs: Array[PackedVector2Array] = []
## The kit pieces it places, by id (read when the map is loaded).
var kits: Dictionary[StringName, KitPiece] = {}
## Whether it places a private kit piece (then it belongs in data/private/maps/).
var private: bool = false


## The map files (public, then private), sorted within each folder.
static func files() -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for folder: String in [PUBLIC_FOLDER, PRIVATE_FOLDER]:
		if not DirAccess.dir_exists_absolute(folder):
			continue
		var names: PackedStringArray = DirAccess.get_files_at(folder)
		names.sort()
		for file: String in names:
			if file.get_extension() == "json":
				result.append(folder.path_join(file))
	return result


## The map with id `p_id` (its file name in data/maps/ or data/private/maps/),
## or null with the reason. Only a plain id is accepted, never a path.
static func by_id(p_id: String, errors: PackedStringArray) -> GameMap:
	if p_id.is_valid_ascii_identifier():
		for folder: String in [PUBLIC_FOLDER, PRIVATE_FOLDER]:
			var path: String = folder.path_join("%s.json" % p_id)
			if FileAccess.file_exists(path):
				return load_file(path, errors)
	errors.append("No map '%s'." % p_id.left(40))
	return null


## The map in `path`, or null with the reasons.
static func load_file(path: String, errors: PackedStringArray) -> GameMap:
	if not FileAccess.file_exists(path):
		errors.append("%s: no such map file." % path)
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var made: GameMap = parse(StringName(path.get_file().get_basename()), parsed, path, errors)
	if made != null:
		made.path = path
	return made


## A map from parsed data (its kit pieces read from their kit.json), or null
## with the reasons (naming `source`).
static func parse(p_id: StringName, data: Variant, source: String, errors: PackedStringArray) -> GameMap:
	if not data is Dictionary:
		errors.append("%s is not a JSON object." % source)
		return null
	var raw: Dictionary = data
	for key: Variant in raw:
		if not KEYS.has(String(key)):
			errors.append("%s: unknown field \"%s\"." % [source, String(key).left(40)])
			return null
	var before: int = errors.size()
	var made: GameMap = GameMap.new()
	made.id = p_id
	made.name = String(raw.get("name", p_id)).left(MapBlock.MAX_TEXT)
	if raw.has("format") and not (MapBlock._is_number(raw["format"]) and int(raw["format"]) == FORMAT):
		errors.append("%s: unknown map format %s." % [source, str(raw["format"]).left(20)])
		return null
	var table: Variant = raw.get("table")
	if not table is Dictionary or not MapBlock._is_number(table.get("width")) or not MapBlock._is_number(table.get("depth")) \
			or float(table["width"]) <= 0.0 or float(table["depth"]) <= 0.0:
		errors.append("%s: \"table\" must be {\"width\", \"depth\"} in inches." % source)
		return null
	made.table_width = float(table["width"])
	made.table_depth = float(table["depth"])
	var ground: Variant = raw.get("ground", PLAIN_GROUND)
	if not ground is String or not (ground as String).is_valid_ascii_identifier():
		errors.append("%s: \"ground\" must be the name of a ground texture." % source)
		return null
	made.ground = ground
	var notes: Variant = raw.get("notes", "")
	if not notes is String:
		errors.append("%s: \"notes\" must be text." % source)
		return null
	made.notes = String(notes).left(MAX_NOTES)
	if raw.has("shape"):
		made.shape = Ground.parse(raw["shape"], made.table_width, made.table_depth, source, errors)
		if made.shape == null:
			return null

	var trench: Variant = raw.get("trench", {})
	var runs: Variant = null
	if trench is Dictionary:
		runs = _parse_runs((trench as Dictionary).get("runs", []))
	if not trench is Dictionary or not MapBlock._is_number((trench as Dictionary).get("seed", 1)) or not (trench as Dictionary).get("duckboards", true) is bool or runs == null:
		errors.append("%s: \"trench\" must be {\"seed\", \"duckboards\", \"runs\": [[[x, z], ...], ...]}." % source)
		return null
	made.duckboard_runs = runs
	made.trench_seed = int(clampf(float(trench.get("seed", 1)), 0.0, MAX_SEED))
	made.duckboards = trench.get("duckboards", true)

	var pieces: Variant = raw.get("pieces", [])
	if not pieces is Array or (pieces as Array).size() > MAX_PIECES:
		errors.append("%s: \"pieces\" must be a list of at most %d placed kit pieces." % [source, MAX_PIECES])
		return null
	for i: int in (pieces as Array).size():
		var placement: Placement = _parse_piece(pieces[i], "%s, piece %d" % [source, i + 1], errors)
		if placement == null:
			continue
		if not made.kits.has(placement.kit):
			var kit: KitPiece = KitPiece.load_by_id(String(placement.kit), errors)
			if kit == null:
				continue
			made.kits[placement.kit] = kit
			made.private = made.private or kit.private
		made.pieces.append(placement)

	var blocks: Variant = raw.get("blocks", [])
	if not blocks is Array or (blocks as Array).size() > MAX_BLOCKS:
		errors.append("%s: \"blocks\" must be a list of at most %d blocks." % [source, MAX_BLOCKS])
		return null
	for i: int in (blocks as Array).size():
		var entry: Dictionary = MapBlock.parse(blocks[i], "%s, block %d" % [source, i + 1], errors, made.shape != null)
		if not entry.is_empty():
			made.blocks.append(entry)
	return made if errors.size() == before else null


static func _parse_piece(raw: Variant, where: String, errors: PackedStringArray) -> Placement:
	if not raw is Dictionary:
		errors.append("%s: a placed piece must be an object." % where)
		return null
	var data: Dictionary = raw
	for key: Variant in data:
		if not PIECE_KEYS.has(String(key)):
			errors.append("%s: unknown field \"%s\"." % [where, String(key).left(40)])
			return null
	var kit: Variant = data.get("kit")
	if not kit is String or not KitPiece.is_valid_id(kit):
		errors.append("%s: \"kit\" must be a kit piece id." % where)
		return null
	var at: Variant = MapBlock._numbers(data.get("at"), 3)
	if at == null:
		at = MapBlock._numbers(data.get("at"), 2)
		if at == null:
			errors.append("%s: \"at\" must be [x, y, z] (or [x, z])." % where)
			return null
		at = [at[0], 0.0, at[1]]
	var turn: Variant = data.get("turn", 0.0)
	var scale: Variant = data.get("scale", 1.0)
	if not MapBlock._is_number(turn):
		errors.append("%s: \"turn\" must be a number of degrees." % where)
		return null
	if MapBlock._is_number(scale):
		scale = [scale, scale, scale]
	scale = MapBlock._numbers(scale, 3)
	var scale_ok: bool = scale != null
	if scale_ok:
		for each: Variant in scale:
			scale_ok = scale_ok and absf(float(each)) >= MIN_SCALE and absf(float(each)) <= MAX_SCALE
	if not scale_ok:
		errors.append("%s: \"scale\" must be a number from %s to %s, or three of them [x, y, z]." % [where, MIN_SCALE, MAX_SCALE])
		return null
	var tilt: Variant = MapBlock._numbers(data.get("tilt", [0.0, 0.0]), 2)
	if tilt == null:
		errors.append("%s: \"tilt\" must be [x, z] in degrees." % where)
		return null
	var name: Variant = data.get("name", "")
	if not name is String or String(name).length() > MapBlock.MAX_TEXT:
		errors.append("%s: \"name\" must be short text." % where)
		return null
	var placement: Placement = Placement.new()
	placement.kit = StringName(kit)
	placement.at = Vector3(at[0], at[1], at[2])
	placement.turn = float(turn)
	placement.scale = Vector3(scale[0], scale[1], scale[2])
	placement.tilt = Vector2(tilt[0], tilt[1])
	placement.name = name
	return placement


## The map as JSON data (ruling 1), defaults left out.
func to_data() -> Dictionary:
	var piece_list: Array = []
	for placement: Placement in pieces:
		var entry: Dictionary = {}
		if placement.name != "":
			entry["name"] = placement.name
		entry["kit"] = String(placement.kit)
		entry["at"] = [MapBlock._round(placement.at.x), MapBlock._round(placement.at.y), MapBlock._round(placement.at.z)]
		if placement.turn != 0.0:
			entry["turn"] = MapBlock._round(placement.turn)
		var s: Vector3 = placement.scale
		if s.x == s.y and s.x == s.z:
			if s.x != 1.0:
				entry["scale"] = MapBlock._round(s.x)
		else:
			entry["scale"] = [MapBlock._round(s.x), MapBlock._round(s.y), MapBlock._round(s.z)]
		if placement.tilt != Vector2.ZERO:
			entry["tilt"] = [MapBlock._round(placement.tilt.x), MapBlock._round(placement.tilt.y)]
		piece_list.append(entry)
	var block_list: Array = []
	for entry: Dictionary in blocks:
		block_list.append(MapBlock.to_data(entry))
	var out: Dictionary = {
		"format": FORMAT, "name": name, "table": {"width": table_width, "depth": table_depth}, "ground": ground,
		"pieces": piece_list, "blocks": block_list,
	}
	if shape != null:
		out["shape"] = shape.to_data()
		out["trench"] = {"seed": trench_seed}
		if not duckboards:
			out["trench"]["duckboards"] = false
		if not duckboard_runs.is_empty():
			var runs: Array = []
			for line: PackedVector2Array in duckboard_runs:
				var points: Array = []
				for p: Vector2 in line:
					points.append([MapBlock._round(p.x), MapBlock._round(p.y)])
				runs.append(points)
			out["trench"]["runs"] = runs
	if notes != "":
		out["notes"] = notes
	return out


## The rules terrain: every block in the world, in the order the game places
## them (pieces first, then blockout). Each entry also carries "source"
## ("piece" or "block"), "index" (into pieces or blocks), "label" (for
## messages) and "key" (which terrain piece it belongs to for objectives).
func terrain_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i: int in pieces.size():
		var placement: Placement = pieces[i]
		var kit: KitPiece = kits[placement.kit]
		var label: String = placement.name if placement.name != "" else "%s (piece %d)" % [kit.name, i + 1]
		var k: int = 0
		for entry: Dictionary in kit.placed_blocks(placement.at, placement.turn, placement.scale, placement.tilt, shape != null):
			k += 1
			entry["source"] = "piece"
			entry["index"] = i
			entry["key"] = "piece %d" % i
			entry["label"] = "%s, block %d" % [label, k]
			result.append(entry)
	for i: int in blocks.size():
		var entry: Dictionary = blocks[i].duplicate()
		entry["source"] = "block"
		entry["index"] = i
		entry["key"] = "group %s" % entry["group"] if entry.has("group") else "block %d" % i
		entry["label"] = String(entry.get("name", "Block %d" % (i + 1)))
		result.append(entry)
	return result


## How many terrain pieces the game places for it.
func terrain_count() -> int:
	var count: int = blocks.size()
	for placement: Placement in pieces:
		count += kits[placement.kit].blocks.size()
	return count


## The commands that shape its ground, if it has any, and place its terrain,
## in terrain_entries() order.
func commands() -> Array[Command]:
	var entries: Array = terrain_entries()
	var result: Array[Command] = []
	if shape != null:
		result.append(SetGroundCommand.new(shape))
	result.append_array(TableSetup.commands({"terrain": entries}, false))
	return result


## The terrain (indices into terrain_entries()) that makes up the objective at
## point `at`: the one terrain piece (a placed kit piece, a group of blocks or
## a single block) whose footprint's bounding rectangle holds the point, the
## smallest if several do. Empty: no terrain on that point.
static func objective_indices(entries: Array[Dictionary], at: Vector2) -> PackedInt32Array:
	var bounds: Dictionary[String, Rect2] = {}
	for entry: Dictionary in entries:
		var box: Rect2 = footprint_bounds(entry)
		var key: String = entry["key"]
		bounds[key] = bounds[key].merge(box) if bounds.has(key) else box
	var best: String = ""
	var best_area: float = INF
	for key: String in bounds:
		var box: Rect2 = bounds[key].grow(0.0001)
		if box.has_point(at) and box.get_area() < best_area:
			best = key
			best_area = box.get_area()
	var result: PackedInt32Array = PackedInt32Array()
	if best == "":
		return result
	for i: int in entries.size():
		if entries[i]["key"] == best:
			result.append(i)
	return result


## The world-axis rectangle around an entry's footprint.
static func footprint_bounds(entry: Dictionary) -> Rect2:
	var piece: TerrainPiece = MapBlock.piece_of(entry)
	var x_axis: Vector2 = piece.local_x_axis()
	var z_axis: Vector2 = Vector2(-x_axis.y, x_axis.x)
	var half: Vector2 = piece.footprint_half_extents()
	var reach: Vector2 = Vector2(
		absf(x_axis.x) * half.x + absf(z_axis.x) * half.y, absf(x_axis.y) * half.x + absf(z_axis.y) * half.y
	)
	return Rect2(piece.footprint_center - reach, reach * 2.0)


const MAX_RUNS: int = 1000
const MAX_RUN_POINTS: int = 4000


## Hand-placed duckboard runs from JSON, or null if they are not lists of
## at least two [x, z] points.
static func _parse_runs(data: Variant) -> Variant:
	if not data is Array or (data as Array).size() > MAX_RUNS:
		return null
	var lines: Array[PackedVector2Array] = []
	for entry: Variant in data:
		if not entry is Array or (entry as Array).size() < 2 or (entry as Array).size() > MAX_RUN_POINTS:
			return null
		var line: PackedVector2Array = PackedVector2Array()
		for point: Variant in entry:
			if not point is Array or (point as Array).size() != 2 or not MapBlock._is_number(point[0]) or not MapBlock._is_number(point[1]):
				return null
			line.append(Vector2(float(point[0]), float(point[1])))
		lines.append(line)
	return lines

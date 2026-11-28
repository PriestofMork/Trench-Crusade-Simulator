class_name MapBlock
extends RefCounted
## One rules block as plain data (brief 016): a box or a ramp, the same shape
## as a TerrainPiece and as a "terrain" entry of a table file. Used for the
## blockout blocks of a map and for a kit piece's collision blocks (there in
## the piece's own coordinates). Only checked data is kept: a block read from
## JSON is refused unless every field has the right type and range.
##
## Fields of an entry: "center" [x, z] (footprint centre), "size" [own x,
## height, own z], "base" (underside height, default 0), "turn" (degrees about
## the vertical axis, default 0), "shape" ("box" or "ramp"; a ramp rises along
## its own +x), "tag" ("none", "sheer", "ladder", "impassable"),
## "blocks_sight" (false: see-through), "cover_max_base_mm" (40, 50 or 60, or
## missing: covers every base), and the labels "name" and "group" (blocks of
## one group count as one terrain piece for objectives; see GameMap).

## Coordinates and sizes must lie within this many inches (any table fits).
const MAX_COORD: float = 1000.0
const MAX_TEXT: int = 128
const KEYS: Array[String] = ["center", "size", "base", "turn", "shape", "tag", "blocks_sight", "cover_max_base_mm", "name", "group"]


## The checked, complete entry of `raw`, or an empty dictionary with the
## reason (naming `where`) in `errors`. Unknown fields are refused.
static func parse(raw: Variant, where: String, errors: PackedStringArray) -> Dictionary:
	if not raw is Dictionary:
		errors.append("%s: a block must be an object." % where)
		return {}
	var data: Dictionary = raw
	for key: Variant in data:
		if not KEYS.has(String(key)):
			errors.append("%s: unknown field \"%s\"." % [where, String(key).left(40)])
			return {}
	var center: Variant = _numbers(data.get("center"), 2)
	var size: Variant = _numbers(data.get("size"), 3)
	if center == null:
		errors.append("%s: \"center\" must be [x, z]." % where)
		return {}
	if size == null or float(size[0]) <= 0.0 or float(size[1]) <= 0.0 or float(size[2]) <= 0.0:
		errors.append("%s: \"size\" must be three positive numbers [own x, height, own z]." % where)
		return {}
	var base: Variant = data.get("base", 0.0)
	var turn: Variant = data.get("turn", 0.0)
	if not _is_number(base) or float(base) < -0.0001:
		errors.append("%s: \"base\" must be a number of at least 0." % where)
		return {}
	if not _is_number(turn):
		errors.append("%s: \"turn\" must be a number of degrees." % where)
		return {}
	var shape: Variant = data.get("shape", "box")
	if not shape is String or not TableSetup.SHAPES.has(shape):
		errors.append("%s: \"shape\" must be \"box\" or \"ramp\"." % where)
		return {}
	var tag: Variant = data.get("tag", "none")
	if not tag is String or not TableSetup.TAGS.has(tag):
		errors.append("%s: \"tag\" must be one of %s." % [where, ", ".join(TableSetup.TAGS.keys())])
		return {}
	var sight: Variant = data.get("blocks_sight", true)
	if not sight is bool:
		errors.append("%s: \"blocks_sight\" must be true or false." % where)
		return {}
	var cover: Variant = data.get("cover_max_base_mm", TerrainPiece.COVERS_EVERY_BASE)
	if not _is_number(cover) or (int(cover) != TerrainPiece.COVERS_EVERY_BASE and not TerrainPiece.COVER_WIDTHS.has(int(cover))):
		errors.append("%s: \"cover_max_base_mm\" must be one of %s." % [where, str(TerrainPiece.COVER_WIDTHS)])
		return {}
	for key: String in ["name", "group"]:
		if data.has(key) and (not data[key] is String or String(data[key]).length() > MAX_TEXT):
			errors.append("%s: \"%s\" must be text of at most %d letters." % [where, key, MAX_TEXT])
			return {}
	var entry: Dictionary = {
		"center": [float(center[0]), float(center[1])],
		"size": [float(size[0]), float(size[1]), float(size[2])],
		"base": maxf(float(base), 0.0),
		"turn": float(turn),
		"shape": shape,
		"tag": tag,
		"blocks_sight": sight,
		"cover_max_base_mm": int(cover),
	}
	for key: String in ["name", "group"]:
		if data.has(key) and String(data[key]) != "":
			entry[key] = data[key]
	return entry


## The entry as it is written to JSON: defaults left out.
static func to_data(entry: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for key: String in ["name", "group"]:
		if entry.has(key):
			out[key] = entry[key]
	out["center"] = [_round(entry["center"][0]), _round(entry["center"][1])]
	out["size"] = [_round(entry["size"][0]), _round(entry["size"][1]), _round(entry["size"][2])]
	if float(entry.get("base", 0.0)) != 0.0:
		out["base"] = _round(entry["base"])
	if float(entry.get("turn", 0.0)) != 0.0:
		out["turn"] = _round(entry["turn"])
	if String(entry.get("shape", "box")) != "box":
		out["shape"] = entry["shape"]
	if String(entry.get("tag", "none")) != "none":
		out["tag"] = entry["tag"]
	if not bool(entry.get("blocks_sight", true)):
		out["blocks_sight"] = false
	if int(entry.get("cover_max_base_mm", 0)) != TerrainPiece.COVERS_EVERY_BASE:
		out["cover_max_base_mm"] = int(entry["cover_max_base_mm"])
	return out


## The entry moved into the world by a placement: turned by `turn_degrees`
## about the vertical axis (the sign of Node3D.rotation.y), scaled by
## `scale` (uniform, about the placement's origin), then moved to `at`
## (x, floor y, z). Labels are kept.
static func placed(entry: Dictionary, at: Vector3, turn_degrees: float, scale: float) -> Dictionary:
	var theta: float = deg_to_rad(turn_degrees)
	var lx: float = float(entry["center"][0]) * scale
	var lz: float = float(entry["center"][1]) * scale
	var x: float = at.x + lx * cos(theta) + lz * sin(theta)
	var z: float = at.z - lx * sin(theta) + lz * cos(theta)
	var size: Array = entry["size"]
	var out: Dictionary = entry.duplicate()
	out["center"] = [_round(x), _round(z)]
	out["size"] = [_round(float(size[0]) * scale), _round(float(size[1]) * scale), _round(float(size[2]) * scale)]
	out["base"] = _round(at.y + float(entry.get("base", 0.0)) * scale)
	out["turn"] = _round(wrapf(float(entry.get("turn", 0.0)) + turn_degrees, -180.0, 180.0))
	return out


## The rules piece of a world entry (id `id`), for checks that need its shape.
static func piece_of(entry: Dictionary, id: int = -1) -> TerrainPiece:
	var size: Array = entry["size"]
	var piece: TerrainPiece = TerrainPiece.new(
		id, Vector2(entry["center"][0], entry["center"][1]), Vector2(size[0], size[2]), deg_to_rad(float(entry.get("turn", 0.0))),
		float(entry.get("base", 0.0)), float(size[1]), TableSetup.TAGS[String(entry.get("tag", "none"))],
		TableSetup.SHAPES[String(entry.get("shape", "box"))], bool(entry.get("blocks_sight", true))
	)
	piece.cover_max_base_mm = int(entry.get("cover_max_base_mm", TerrainPiece.COVERS_EVERY_BASE))
	return piece


static func _is_number(value: Variant) -> bool:
	return (value is int or value is float) and absf(float(value)) <= MAX_COORD and not is_nan(float(value))


static func _numbers(value: Variant, count: int) -> Variant:
	if not value is Array or (value as Array).size() != count:
		return null
	for each: Variant in value:
		if not _is_number(each):
			return null
	return value


## Keeps file values short and stable: 0.0001" and 0.0001° (sin and cos,
## and the editor's 32-bit transforms, leave crumbs).
static func _round(value: Variant) -> float:
	return snappedf(float(value), 0.0001)

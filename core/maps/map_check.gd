class_name MapCheck
extends RefCounted
## The map editor's Check (brief 016, ruling 4): the problems of a map, as
## lines a map maker can act on. Works on the map's rules terrain
## (GameMap.terrain_entries()), so it sees exactly what the game will.
## - Two blocks overlap: their volumes share more than TOLERANCE in every
##   direction (ramps are measured as their bounding box, so a ramp leaning
##   on a block it touches is fine, one dug into it is not).
## - A placed kit piece has no collision blocks.
## - A block floats above nothing: its underside is above the table and no
##   other block reaches up to it under or beside its footprint. On shaped
##   ground (brief 021): above all the ground under it.
## - A block is buried: its top is under all the ground over its footprint.
## - An objective point of a scenario has no terrain on it.
## - A block reaches outside the table.
## - A kit piece still has a starting box from the TTS importer ("auto",
##   brief 017): one line per kit piece. Overlaps, floating and reaching
##   outside the table are not listed for an auto box: those boxes are rough
##   until refined. Nor are
##   overlaps with a flat block (under FLAT high: a floor tile or mat), which
##   are harmless for the rules.

const TOLERANCE: float = 0.02
## Blocks lower than this (inches) are flat: overlapping them is not listed.
const FLAT: float = 0.25
## How far beside a block another may stand and still hold it up.
const SUPPORT_REACH: float = 0.05


## The problems of `map`, checked against the objective points of
## `scenarios` (those of its table size). Empty: nothing found.
static func problems(map: GameMap, scenarios: Array[Scenario] = []) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var entries: Array[Dictionary] = map.terrain_entries()
	var pieces: Array[TerrainPiece] = []
	for i: int in entries.size():
		pieces.append(MapBlock.piece_of(entries[i], i))

	var auto_uses: Dictionary[StringName, int] = {}
	for i: int in map.pieces.size():
		var kit: KitPiece = map.kits[map.pieces[i].kit]
		if kit.blocks.is_empty():
			result.append("%s has no collision blocks." % _piece_label(map, i))
		if kit.has_auto_blocks():
			auto_uses[kit.id] = auto_uses.get(kit.id, 0) + 1
	var auto_ids: Array = auto_uses.keys()
	auto_ids.sort()
	for kit_id: StringName in auto_ids:
		result.append("Auto collision: kit piece '%s' (%s, placed %d times) still has its starting box; refine it in its kit scene." % [kit_id, map.kits[kit_id].name, auto_uses[kit_id]])

	var auto: PackedByteArray = PackedByteArray()
	auto.resize(entries.size())
	for i: int in entries.size():
		auto[i] = 1 if bool(entries[i].get("auto", false)) else 0
	var flat: PackedByteArray = PackedByteArray()
	flat.resize(entries.size())
	for i: int in entries.size():
		flat[i] = 1 if pieces[i].height < FLAT else 0

	# Sweep along x over each footprint's bounding rectangle: only blocks whose
	# rectangles meet are compared.
	var bounds: Array[Rect2] = []
	var order: Array[int] = []
	for i: int in entries.size():
		bounds.append(GameMap.footprint_bounds(entries[i]))
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return bounds[a].position.x < bounds[b].position.x)
	var found: Array[Vector2i] = []
	for k: int in order.size():
		var i: int = order[k]
		for m: int in range(k + 1, order.size()):
			var j: int = order[m]
			if bounds[j].position.x > bounds[i].end.x:
				break
			if auto[i] == 1 or auto[j] == 1 or flat[i] == 1 or flat[j] == 1 or not bounds[i].intersects(bounds[j]):
				continue
			if overlap(pieces[i], pieces[j]):
				found.append(Vector2i(mini(i, j), maxi(i, j)))
	found.sort()
	for pair: Vector2i in found:
		result.append("%s and %s overlap." % [entries[pair.x]["label"], entries[pair.y]["label"]])

	for i: int in pieces.size():
		if auto[i] == 1:
			continue
		var under: Vector2 = ground_under(map.shape, pieces[i])
		if pieces[i].base_height > under.y + TOLERANCE and not _supported(pieces, i):
			if map.shape == null:
				result.append("%s floats %s\" above nothing." % [entries[i]["label"], num(pieces[i].base_height)])
			else:
				result.append("%s floats %s\" above the ground." % [entries[i]["label"], num(pieces[i].base_height - under.y)])
		elif map.shape != null and pieces[i].top_max() <= under.x + TOLERANCE:
			result.append("%s is buried in the ground." % entries[i]["label"])

	var table: Rect2 = Rect2(0, 0, map.table_width, map.table_depth).grow(TOLERANCE)
	for i: int in pieces.size():
		var box: Rect2 = bounds[i]
		if auto[i] == 0 and not table.encloses(box):
			result.append("%s reaches outside the %s\" × %s\" table." % [entries[i]["label"], num(map.table_width), num(map.table_depth)])

	for scenario: Scenario in scenarios:
		if not is_equal_approx(scenario.table_width, map.table_width) or not is_equal_approx(scenario.table_depth, map.table_depth):
			continue
		for objective: Scenario.Objective in scenario.objectives:
			if GameMap.objective_indices(entries, objective.at).is_empty():
				result.append("%s: objective \"%s\" at (%s, %s) has no terrain on it." % [scenario.name, objective.name, num(objective.at.x), num(objective.at.y)])
	return result


## The lowest and highest ground under a block's footprint (looked at every
## 0.25" or so).
static func ground_under(shape: Ground, piece: TerrainPiece) -> Vector2:
	if shape == null:
		return Vector2.ZERO
	var x_axis: Vector2 = piece.local_x_axis()
	var z_axis: Vector2 = Vector2(-x_axis.y, x_axis.x)
	var half: Vector2 = piece.footprint_half_extents()
	var nx: int = maxi(ceili(half.x * 2.0 / Ground.CELL), 1)
	var nz: int = maxi(ceili(half.y * 2.0 / Ground.CELL), 1)
	var found: Vector2 = Vector2(INF, -INF)
	for iz: int in nz + 1:
		for ix: int in nx + 1:
			var h: float = shape.height_at(piece.footprint_center + x_axis * half.x * (2.0 * ix / nx - 1.0) + z_axis * half.y * (2.0 * iz / nz - 1.0))
			found = Vector2(minf(found.x, h), maxf(found.y, h))
	return found


## A number for messages: 18 rather than 18.0, at most two decimals.
static func num(value: float) -> String:
	var rounded: float = snappedf(value, 0.01)
	return str(int(rounded)) if rounded == floorf(rounded) else str(rounded)


static func _piece_label(map: GameMap, i: int) -> String:
	var placement: GameMap.Placement = map.pieces[i]
	return placement.name if placement.name != "" else "%s (piece %d)" % [map.kits[placement.kit].name, i + 1]


## Whether two blocks' volumes overlap by more than TOLERANCE (footprints by
## separating axes, heights as intervals).
static func overlap(a: TerrainPiece, b: TerrainPiece, margin: float = -TOLERANCE) -> bool:
	if a.base_height >= b.top_max() + margin or b.base_height >= a.top_max() + margin:
		return false
	return footprints_overlap(a, b, margin)


## Whether two footprints overlap, each grown by `margin` (negative: shrunk).
static func footprints_overlap(a: TerrainPiece, b: TerrainPiece, margin: float) -> bool:
	var axes: Array[Vector2] = []
	for piece: TerrainPiece in [a, b]:
		var x_axis: Vector2 = piece.local_x_axis()
		axes.append(x_axis)
		axes.append(Vector2(-x_axis.y, x_axis.x))
	var d: Vector2 = b.footprint_center - a.footprint_center
	for axis: Vector2 in axes:
		if absf(d.dot(axis)) >= _reach(a, axis) + _reach(b, axis) + 2.0 * margin:
			return false
	return true


## Half the width of a footprint along `axis`.
static func _reach(piece: TerrainPiece, axis: Vector2) -> float:
	var x_axis: Vector2 = piece.local_x_axis()
	var z_axis: Vector2 = Vector2(-x_axis.y, x_axis.x)
	var half: Vector2 = piece.footprint_half_extents()
	return absf(axis.dot(x_axis)) * half.x + absf(axis.dot(z_axis)) * half.y


## Whether some other block reaches up to block i's underside, under or just
## beside its footprint.
static func _supported(pieces: Array[TerrainPiece], i: int) -> bool:
	var block: TerrainPiece = pieces[i]
	for j: int in pieces.size():
		var other: TerrainPiece = pieces[j]
		if j == i or other.base_height >= block.base_height:
			continue
		if other.top_max() < block.base_height - SUPPORT_REACH:
			continue
		if footprints_overlap(block, other, SUPPORT_REACH):
			return true
	return false

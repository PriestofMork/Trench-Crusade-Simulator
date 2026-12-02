class_name Ground
extends RefCounted
## The shaped ground of a table (brief 021): one height per corner of a 0.25"
## grid, above or below 0. A map without one is flat at 0 and has no Ground.
##
## Between neighbouring corners, ground up to the steep slope angle is a slope
## and is walked. Anything steeper is a *wall*: a vertical step somewhere on the
## line between the two corners (the crossing, at a share `t` along it). The
## crossings of neighbouring lines are joined to a wall outline inside each
## cell, then slid along their grid lines until the outline runs as straight as
## it can (_relax()). So a wall is a thin vertical face with a smooth outline,
## and the rules and the drawing use exactly the same one.
##
## A cell without walls is two flat triangles. A cell with walls is a fan of
## triangles round a middle point: where two grid lines are crossed the wall
## runs straight from one crossing to the other; where one, three or four are,
## each crossing is joined to the cell's centre (a wall with an open end runs
## out to nothing there).
##
## Immutable once built for a game. The map editor changes heights through
## set_region(). Derived lookups for the rules are built by index().

const CELL: float = 0.25
## Heights are stored in this step, inches.
const HEIGHT_STEP: float = 0.01
const MAX_HEIGHT: float = 20.0
## The biggest grid read from a file (a 96" table is 385 corners wide).
const MAX_NODES_SIDE: int = 1025
## A wall whose step is lower than this where it is met (its open end) does
## not stop anything, inches.
const MIN_STEP: float = 0.3
## How far a base may reach into a wall: the outline is made of short straight
## parts, so a base touching one may dip this far into the next.
const WALL_SLACK: float = 0.03
## A line of sight this little under the ground only grazes it.
const SIGHT_SLACK: float = 0.03
const SIGHT_STEP: float = 0.125
## How far around a cell its list of walls reaches (a base, and a step).
const NEAR: float = 1.75
## How long a part of a walk is checked against one such list.
const WALK_PART: float = 0.5
const RELAX_ROUNDS: int = 8
const TILE_CELLS: int = 4

## Cell marks: the wall style of a trench cell (0: not a trench), plus RAMP and
## NO_DUCKBOARD (brief 021b; only for drawing).
enum Style { NONE, BOARD, MUD, BANK }
const STYLE_NAMES: Array[String] = ["none", "board", "mud", "bank"]
const STYLE_MASK: int = 3
const RAMP: int = 4
const NO_DUCKBOARD: int = 8

enum Kind { FLAT, SLOPE, WALL }


## One straight part of a wall, inside one cell.
class Wall:
	extends RefCounted
	var a: Vector2
	var b: Vector2
	## Unit normal pointing to the high side.
	var high: Vector2
	## Heights on the two sides, at a and at b.
	var top_a: float
	var top_b: float
	var low_a: float
	var low_b: float
	var cell: int

	## How far along from a to b the point closest to p is (0 to 1).
	func along(p: Vector2) -> float:
		var d: Vector2 = b - a
		var l: float = d.length_squared()
		return clampf((p - a).dot(d) / l, 0.0, 1.0) if l > 1e-12 else 0.0

	func top_at(t: float) -> float:
		return lerpf(top_a, top_b, t)

	func low_at(t: float) -> float:
		return lerpf(low_a, low_b, t)

	func rise_at(t: float) -> float:
		return lerpf(top_a - low_a, top_b - low_b, t)


var cells_x: int
var cells_z: int
var nodes_x: int
var nodes_z: int
var heights: PackedFloat32Array
## Per cell: Style, plus RAMP.
var marks: PackedByteArray
var min_height: float = 0.0
var max_height: float = 0.0
var walls: Array[Wall] = []

## Per corner: where the line to the next corner in x (z) is crossed by a
## wall, as a share of its length; -1 for no wall.
var _tx: PackedFloat32Array
var _tz: PackedFloat32Array
## Cells with a wall: [middle x, middle z (0 to 1 in the cell), the middle's
## height on the side of each of the four corners].
var _fans: Dictionary[int, PackedFloat64Array] = {}
var _kind: PackedByteArray
## Running totals (one wider than the cells): cells that are not flat, and
## cells with a wall, left of and above each corner.
var _sum_rough: PackedInt32Array
var _sum_wall: PackedInt32Array
## Per cell, at least how far any point of it is from a wall, inches.
var _wall_distance: PackedFloat32Array
var _tiles_x: int
var _tiles_z: int
var _tile_max: PackedFloat32Array
var _tile_walls: Array[PackedInt32Array] = []
var _middles: PackedVector2Array = PackedVector2Array()
## Per cell, the walls near it; filled when first asked, possibly from worker
## threads, so only under _lock.
var _near_walls: Dictionary[int, PackedInt32Array] = {}
var _lock: Mutex = Mutex.new()
var _NO_WALLS: PackedInt32Array = PackedInt32Array()

const RISE: float = CELL * tan(deg_to_rad(TerrainRules.STEEP_SLOPE_DEGREES)) + 0.0001


func _init(width: float, depth: float, p_heights: PackedFloat32Array = PackedFloat32Array(), p_marks: PackedByteArray = PackedByteArray()) -> void:
	cells_x = maxi(ceili(width / CELL - 0.001), 1)
	cells_z = maxi(ceili(depth / CELL - 0.001), 1)
	nodes_x = cells_x + 1
	nodes_z = cells_z + 1
	heights = p_heights.duplicate()
	heights.resize(nodes_x * nodes_z)
	marks = p_marks.duplicate()
	marks.resize(cells_x * cells_z)
	_tx.resize(heights.size())
	_tz.resize(heights.size())
	set_region(Rect2i(0, 0, nodes_x, nodes_z))


## A ground for the rules, with every lookup built.
static func make(width: float, depth: float, p_heights: PackedFloat32Array, p_marks: PackedByteArray = PackedByteArray()) -> Ground:
	var ground: Ground = Ground.new(width, depth, p_heights, p_marks)
	ground.index()
	return ground


# --- Data -----------------------------------------------------------------


## The ground as JSON data: whole numbers of HEIGHT_STEP and the cell marks,
## both squeezed and written as text.
func to_data() -> Dictionary:
	var raw: PackedByteArray = PackedByteArray()
	raw.resize(heights.size() * 2)
	for i: int in heights.size():
		raw.encode_s16(i * 2, roundi(heights[i] / HEIGHT_STEP))
	var out: Dictionary = {
		"cell": CELL, "size": [nodes_x, nodes_z],
		"heights": Marshalls.raw_to_base64(raw.compress(FileAccess.COMPRESSION_DEFLATE)),
	}
	for mark: int in marks:
		if mark != 0:
			out["trench"] = Marshalls.raw_to_base64(marks.compress(FileAccess.COMPRESSION_DEFLATE))
			break
	return out


## The ground `data` describes for a table of this size, or null with the
## reason. Everything is checked; nothing is trusted.
static func parse(data: Variant, width: float, depth: float, where: String, errors: PackedStringArray) -> Ground:
	var sheet: Dictionary = parse_sheet(data, width, depth, where, errors)
	return make(width, depth, sheet["heights"], sheet["marks"]) if not sheet.is_empty() else null


## The checked heights and marks of `data`, or {} with the reason.
static func parse_sheet(data: Variant, width: float, depth: float, where: String, errors: PackedStringArray) -> Dictionary:
	if not data is Dictionary:
		errors.append("%s: the ground heights must be an object." % where)
		return {}
	var raw: Dictionary = data
	for key: Variant in raw:
		if not ["cell", "size", "heights", "trench"].has(String(key)):
			errors.append("%s: unknown ground field \"%s\"." % [where, String(key).left(40)])
			return {}
	if not MapBlock._is_number(raw.get("cell")) or not is_equal_approx(float(raw["cell"]), CELL):
		errors.append("%s: the ground's \"cell\" must be %s." % [where, CELL])
		return {}
	var nx: int = maxi(ceili(width / CELL - 0.001), 1) + 1
	var nz: int = maxi(ceili(depth / CELL - 0.001), 1) + 1
	var size: Variant = MapBlock._numbers(raw.get("size"), 2)
	if size == null or int(size[0]) != nx or int(size[1]) != nz or nx > MAX_NODES_SIDE or nz > MAX_NODES_SIDE:
		errors.append("%s: the ground's \"size\" must be [%d, %d] for this table (at most %d)." % [where, nx, nz, MAX_NODES_SIDE])
		return {}
	var bytes: PackedByteArray = _bytes(raw.get("heights"), nx * nz * 2)
	if bytes.is_empty():
		errors.append("%s: the ground's \"heights\" cannot be read." % where)
		return {}
	var values: PackedFloat32Array = PackedFloat32Array()
	values.resize(nx * nz)
	for i: int in values.size():
		values[i] = bytes.decode_s16(i * 2) * HEIGHT_STEP
		if absf(values[i]) > MAX_HEIGHT:
			errors.append("%s: a ground height is more than %s\" from the tabletop." % [where, MAX_HEIGHT])
			return {}
	var cells: PackedByteArray = PackedByteArray()
	cells.resize((nx - 1) * (nz - 1))
	if raw.has("trench"):
		cells = _bytes(raw["trench"], cells.size())
		if cells.is_empty():
			errors.append("%s: the ground's \"trench\" cells cannot be read." % where)
			return {}
		for mark: int in cells:
			if mark & ~(STYLE_MASK | RAMP | NO_DUCKBOARD) != 0:
				errors.append("%s: unknown trench cell %d." % [where, mark])
				return {}
	return {"heights": values, "marks": cells}


static func _bytes(text: Variant, size: int) -> PackedByteArray:
	# Squeezed data is never much bigger than what it holds.
	if not text is String or (text as String).length() > size * 2 + 1024 or (text as String).is_empty():
		return PackedByteArray()
	var squeezed: PackedByteArray = Marshalls.base64_to_raw(text)
	if squeezed.is_empty():
		return PackedByteArray()
	var bytes: PackedByteArray = squeezed.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	return bytes if bytes.size() == size else PackedByteArray()


func same_as(other: Ground) -> bool:
	return cells_x == other.cells_x and cells_z == other.cells_z and heights == other.heights and marks == other.marks


# --- Building --------------------------------------------------------------


func node(ix: int, iz: int) -> int:
	return iz * nodes_x + ix


func corner_height(ix: int, iz: int) -> float:
	return heights[iz * nodes_x + ix]


## Works the walls out again after the heights of the corners in `changed`
## changed. Returns the cells whose shape may have changed.
func set_region(changed: Rect2i) -> Rect2i:
	var all: Rect2i = Rect2i(0, 0, nodes_x, nodes_z)
	# Smoothing carries a change RELAX_ROUNDS crossings on, and itself reads
	# as far again.
	var kept: Rect2i = changed.grow(RELAX_ROUNDS + 1).intersection(all)
	var read: Rect2i = changed.grow(2 * RELAX_ROUNDS + 2).intersection(all)
	_relax(read, kept)
	var cells: Rect2i = kept.grow_individual(1, 1, 0, 0).intersection(Rect2i(0, 0, cells_x, cells_z))
	for iz: int in range(cells.position.y, cells.end.y):
		for ix: int in range(cells.position.x, cells.end.x):
			var cell: int = iz * cells_x + ix
			var n: int = iz * nodes_x + ix
			if _tx[n] < 0.0 and _tz[n] < 0.0 and _tx[n + nodes_x] < 0.0 and _tz[n + 1] < 0.0:
				_fans.erase(cell)
			else:
				_fans[cell] = _fan(ix, iz)
	return cells


## Finds the wall crossings on the grid lines in `read` and slides each along
## its line towards the straight line between its neighbours; only those in
## `kept` are changed.
func _relax(read: Rect2i, kept: Rect2i) -> void:
	var slot: Dictionary[int, int] = {}
	var ids: PackedInt32Array = PackedInt32Array()
	for iz: int in range(read.position.y, read.end.y):
		for ix: int in range(read.position.x, read.end.x):
			var n: int = iz * nodes_x + ix
			var h: float = heights[n]
			if ix < cells_x and absf(heights[n + 1] - h) > RISE:
				slot[2 * n] = ids.size()
				ids.append(2 * n)
			if iz < cells_z and absf(heights[n + nodes_x] - h) > RISE:
				slot[2 * n + 1] = ids.size()
				ids.append(2 * n + 1)
	var count: int = ids.size()
	var t: PackedFloat32Array = PackedFloat32Array()
	t.resize(count)
	t.fill(0.5)
	# Per crossing and side, the crossing it is joined to there, -1 for the
	# cell's centre, -2 for nothing (the edge of the table).
	var next: PackedInt32Array = PackedInt32Array()
	next.resize(count * 2)
	var centres: PackedVector2Array = PackedVector2Array()
	centres.resize(count * 2)
	for k: int in count:
		var n: int = ids[k] >> 1
		var ix: int = n % nodes_x
		var iz: int = n / nodes_x
		for side: int in 2:
			var cx: int = ix - side if ids[k] & 1 == 1 else ix
			var cz: int = iz if ids[k] & 1 == 1 else iz - side
			next[2 * k + side] = -2
			if cx < 0 or cz < 0 or cx >= cells_x or cz >= cells_z:
				continue
			var m: int = cz * nodes_x + cx
			var others: int = 0
			var last: int = -1
			for e: int in [2 * m, 2 * m + 1, 2 * (m + nodes_x), 2 * (m + 1) + 1]:
				if e != ids[k] and slot.has(e):
					others += 1
					last = slot[e]
			next[2 * k + side] = last if others == 1 else -1
			centres[2 * k + side] = Vector2(cx + 0.5, cz + 0.5)
	for _round: int in RELAX_ROUNDS:
		var fresh: PackedFloat32Array = t.duplicate()
		for k: int in count:
			if next[2 * k] == -2 or next[2 * k + 1] == -2:
				continue
			var p: Vector2 = centres[2 * k] if next[2 * k] < 0 else _crossing(ids[next[2 * k]], t[next[2 * k]])
			var q: Vector2 = centres[2 * k + 1] if next[2 * k + 1] < 0 else _crossing(ids[next[2 * k + 1]], t[next[2 * k + 1]])
			var n: int = ids[k] >> 1
			var want: float
			if ids[k] & 1 == 0:
				var run: float = q.y - p.y
				want = p.x + (n / nodes_x - p.y) / run * (q.x - p.x) - n % nodes_x if absf(run) > 0.001 else 0.5
			else:
				var run: float = q.x - p.x
				want = p.y + (n % nodes_x - p.x) / run * (q.y - p.y) - n / nodes_x if absf(run) > 0.001 else 0.5
			fresh[k] = clampf(lerpf(t[k], want, 0.8), 0.06, 0.94)
		t = fresh
	for iz: int in range(kept.position.y, kept.end.y):
		for ix: int in range(kept.position.x, kept.end.x):
			var n: int = iz * nodes_x + ix
			_tx[n] = t[slot[2 * n]] if slot.has(2 * n) else -1.0
			_tz[n] = t[slot[2 * n + 1]] if slot.has(2 * n + 1) else -1.0


## A crossing's place, in cells.
func _crossing(id: int, t: float) -> Vector2:
	var n: int = id >> 1
	var at: Vector2 = Vector2(n % nodes_x, n / nodes_x)
	if id & 1 == 0:
		at.x += t
	else:
		at.y += t
	return at


## The four corners' heights of a cell, in order round it.
func _corners(ix: int, iz: int) -> PackedFloat64Array:
	var n: int = iz * nodes_x + ix
	return PackedFloat64Array([heights[n], heights[n + 1], heights[n + nodes_x + 1], heights[n + nodes_x]])


## Per side of a cell (corner k to corner k + 1), where the wall crosses it,
## in the cell (0 to 1); x = -1 where none does.
func _crossings(ix: int, iz: int) -> PackedVector2Array:
	var n: int = iz * nodes_x + ix
	return PackedVector2Array([
		Vector2(_tx[n], 0.0) if _tx[n] >= 0.0 else Vector2(-1, 0),
		Vector2(1.0, _tz[n + 1]) if _tz[n + 1] >= 0.0 else Vector2(-1, 0),
		Vector2(_tx[n + nodes_x], 1.0) if _tx[n + nodes_x] >= 0.0 else Vector2(-1, 0),
		Vector2(0.0, _tz[n]) if _tz[n] >= 0.0 else Vector2(-1, 0),
	])


const _CORNER: Array[Vector2] = [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]


func _fan(ix: int, iz: int) -> PackedFloat64Array:
	var h: PackedFloat64Array = _corners(ix, iz)
	var x: PackedVector2Array = _crossings(ix, iz)
	var count: int = 0
	var first: int = -1
	var middle: Vector2 = Vector2.ZERO
	for k: int in 4:
		if x[k].x >= 0.0:
			count += 1
			first = k
			middle += x[k]
	middle = middle / 2.0 if count == 2 else Vector2(0.5, 0.5)
	var result: PackedFloat64Array = PackedFloat64Array([middle.x, middle.y, 0, 0, 0, 0])
	# Corners with no wall between them are one side: round from the first wall.
	var group: PackedInt32Array = PackedInt32Array()
	for step: int in range(1, 5):
		var corner: int = (first + step) % 4
		group.append(corner)
		if x[corner].x < 0.0 and step < 4:
			continue
		var sum: float = 0.0
		var weight: float = 0.0
		for c: int in group:
			# Two crossings: the wall's own ends decide, so its top runs straight.
			var counts: bool = count != 2 or x[c].x >= 0.0 or x[(c + 3) % 4].x >= 0.0
			if counts:
				var w: float = 2.0 if group.size() == 1 else 1.0
				sum += h[c] * w
				weight += w
		for c: int in group:
			result[2 + c] = sum / weight
		group = PackedInt32Array()
	return result


## The triangles of cell (ix, iz) and, in `faces`, the wall faces in it (four
## corners each: top a, top b, low b, low a), in inches.
func cell_triangles(ix: int, iz: int, triangles: PackedVector3Array, faces: PackedVector3Array) -> void:
	var h: PackedFloat64Array = _corners(ix, iz)
	var corner: Array[Vector3] = []
	for k: int in 4:
		corner.append(Vector3((ix + _CORNER[k].x) * CELL, h[k], (iz + _CORNER[k].y) * CELL))
	var fan: PackedFloat64Array = _fans.get(iz * cells_x + ix, PackedFloat64Array())
	if fan.is_empty():
		triangles.append_array([corner[0], corner[1], corner[2], corner[0], corner[2], corner[3]])
		return
	var x: PackedVector2Array = _crossings(ix, iz)
	for k: int in 4:
		var l: int = (k + 1) % 4
		var mid_k: Vector3 = Vector3((ix + fan[0]) * CELL, fan[2 + k], (iz + fan[1]) * CELL)
		var mid_l: Vector3 = Vector3(mid_k.x, fan[2 + l], mid_k.z)
		if x[k].x < 0.0:
			triangles.append_array([corner[k], corner[l], mid_k])
			continue
		var at_k: Vector3 = Vector3((ix + x[k].x) * CELL, h[k], (iz + x[k].y) * CELL)
		var at_l: Vector3 = Vector3(at_k.x, h[l], at_k.z)
		triangles.append_array([corner[k], at_k, mid_k, at_l, corner[l], mid_l])
		if h[k] > h[l]:
			faces.append_array([mid_k, at_k, at_l, mid_l])
		else:
			faces.append_array([at_l, mid_l, mid_k, at_k])


func has_wall(ix: int, iz: int) -> bool:
	return _fans.has(iz * cells_x + ix)


func is_flat(ix: int, iz: int) -> bool:
	var n: int = iz * nodes_x + ix
	var h: float = heights[n]
	return heights[n + 1] == h and heights[n + nodes_x] == h and heights[n + nodes_x + 1] == h


## The lookups the rules use.
func index() -> void:
	min_height = INF
	max_height = -INF
	for h: float in heights:
		min_height = minf(min_height, h)
		max_height = maxf(max_height, h)
	_kind.resize(cells_x * cells_z)
	_sum_rough.resize(nodes_x * nodes_z)
	_sum_wall.resize(nodes_x * nodes_z)
	_tiles_x = ceili(float(cells_x) / TILE_CELLS)
	_tiles_z = ceili(float(cells_z) / TILE_CELLS)
	_tile_max.resize(_tiles_x * _tiles_z)
	_tile_max.fill(-INF)
	_tile_walls.clear()
	_tile_walls.resize(_tiles_x * _tiles_z)
	walls.clear()
	_middles.clear()
	_near_walls.clear()
	for iz: int in cells_z:
		var rough: int = 0
		var wall: int = 0
		for ix: int in cells_x:
			var cell: int = iz * cells_x + ix
			var n: int = iz * nodes_x + ix
			var a: float = heights[n]
			var b: float = heights[n + 1]
			var c: float = heights[n + nodes_x]
			var d: float = heights[n + nodes_x + 1]
			var tile: int = (iz / TILE_CELLS) * _tiles_x + ix / TILE_CELLS
			_tile_max[tile] = maxf(_tile_max[tile], maxf(maxf(a, b), maxf(c, d)))
			var kind: Kind = Kind.FLAT
			if _fans.has(cell):
				kind = Kind.WALL
				wall += 1
				var before: int = walls.size()
				_add_walls(ix, iz, walls)
				for i: int in range(before, walls.size()):
					_tile_walls[tile].append(i)
					_middles.append((walls[i].a + walls[i].b) * 0.5)
			elif a != b or a != c or a != d:
				kind = Kind.SLOPE
			_kind[cell] = kind
			if kind != Kind.FLAT:
				rough += 1
			_sum_rough[n + nodes_x + 1] = _sum_rough[n + 1] + rough
			_sum_wall[n + nodes_x + 1] = _sum_wall[n + 1] + wall
	_measure_walls()


## The walls of a cell that has some, added to `into`.
func _add_walls(ix: int, iz: int, into: Array[Wall]) -> void:
	var h: PackedFloat64Array = _corners(ix, iz)
	var x: PackedVector2Array = _crossings(ix, iz)
	var fan: PackedFloat64Array = _fans[iz * cells_x + ix]
	var sides: PackedInt32Array = PackedInt32Array()
	for k: int in 4:
		if x[k].x >= 0.0:
			sides.append(k)
	var origin: Vector2 = Vector2(ix, iz)
	if sides.size() == 2:
		# From the first crossing to the second; its left and right sides are
		# the corners after and before the first crossing.
		var k: int = sides[0]
		var m: int = sides[1]
		_add_wall(
			origin + x[k], origin + x[m], h[(k + 1) % 4], h[k], h[m], h[(m + 1) % 4], ix, iz, into
		)
		return
	var middle: Vector2 = origin + Vector2(fan[0], fan[1])
	for k: int in sides:
		var l: int = (k + 1) % 4
		_add_wall(origin + x[k], middle, h[l], h[k], fan[2 + l], fan[2 + k], ix, iz, into)


## A wall from a to b (in cells) with the heights on the side of corner
## k + 1 (`one`) and of corner k (`other`), at a and at b. Going round the
## cell's corners, the side of corner k + 1 lies on the left of the way into
## the cell in the (x, z) plane as Vector2 (normal (d.y, -d.x)).
func _add_wall(a: Vector2, b: Vector2, one_a: float, other_a: float, one_b: float, other_b: float, ix: int, iz: int, into: Array[Wall]) -> void:
	var wall: Wall = Wall.new()
	wall.a = a * CELL
	wall.b = b * CELL
	var d: Vector2 = wall.b - wall.a
	if d.length_squared() < 1e-10:
		return
	# Which side of the line corner k + 1 is on: told from the line's start,
	# whose grid line runs from corner k to corner k + 1.
	var along: Vector2
	if is_equal_approx(a.y, float(iz)):
		along = Vector2(1, 0)
	elif is_equal_approx(a.x, float(ix + 1)):
		along = Vector2(0, 1)
	elif is_equal_approx(a.y, float(iz + 1)):
		along = Vector2(-1, 0)
	else:
		along = Vector2(0, -1)
	var normal: Vector2 = Vector2(d.y, -d.x).normalized()
	if normal.dot(along) < 0.0:
		normal = -normal
	if one_a + one_b >= other_a + other_b:
		wall.high = normal
		wall.top_a = one_a
		wall.top_b = one_b
		wall.low_a = other_a
		wall.low_b = other_b
	else:
		wall.high = -normal
		wall.top_a = other_a
		wall.top_b = other_b
		wall.low_a = one_a
		wall.low_b = one_b
	wall.cell = iz * cells_x + ix
	into.append(wall)


## At least how far each cell is from the nearest wall.
func _measure_walls() -> void:
	_wall_distance.resize(cells_x * cells_z)
	_wall_distance.fill(1000.0)
	if walls.is_empty():
		return
	for cell: int in _fans:
		_wall_distance[cell] = 0.0
	for back: int in 2:
		for j: int in cells_z:
			var iz: int = cells_z - 1 - j if back == 1 else j
			var dz: int = 1 if back == 1 else -1
			var row: bool = iz + dz >= 0 and iz + dz < cells_z
			for i: int in cells_x:
				var ix: int = cells_x - 1 - i if back == 1 else i
				var cell: int = iz * cells_x + ix
				var best: float = _wall_distance[cell]
				if best == 0.0:
					continue
				if ix + dz >= 0 and ix + dz < cells_x:
					best = minf(best, _wall_distance[cell + dz] + 1.0)
				if row:
					var other: int = cell + dz * cells_x
					best = minf(best, _wall_distance[other] + 1.0)
					if ix > 0:
						best = minf(best, _wall_distance[other - 1] + 1.4142)
					if ix < cells_x - 1:
						best = minf(best, _wall_distance[other + 1] + 1.4142)
				_wall_distance[cell] = best
	# Steps of 1 and 1.4142 overstate a distance by up to 8%, and the two
	# points may be anywhere in their cells.
	for cell: int in _wall_distance.size():
		_wall_distance[cell] = maxf(_wall_distance[cell] * 0.92 - 1.4143, 0.0) * CELL


# --- Heights ---------------------------------------------------------------


## The height of the ground at p (the nearest point of the table beyond it).
func height_at(p: Vector2) -> float:
	var u: float = p.x / CELL
	var v: float = p.y / CELL
	var ix: int = clampi(floori(u), 0, cells_x - 1)
	var iz: int = clampi(floori(v), 0, cells_z - 1)
	u = clampf(u - ix, 0.0, 1.0)
	v = clampf(v - iz, 0.0, 1.0)
	var n: int = iz * nodes_x + ix
	if _fans.has(iz * cells_x + ix):
		return _fan_height(ix, iz, Vector2(u, v))
	var a: float = heights[n]
	var d: float = heights[n + nodes_x + 1]
	if u >= v:
		var b: float = heights[n + 1]
		return a + u * (b - a) + v * (d - b)
	var c: float = heights[n + nodes_x]
	return a + v * (c - a) + u * (d - c)


func _fan_height(ix: int, iz: int, p: Vector2) -> float:
	var fan: PackedFloat64Array = _fans[iz * cells_x + ix]
	var middle: Vector2 = Vector2(fan[0], fan[1])
	var q: Vector2 = p - middle
	var h: PackedFloat64Array = _corners(ix, iz)
	for k: int in 4:
		var l: int = (k + 1) % 4
		var to_k: Vector2 = _CORNER[k] - middle
		var to_l: Vector2 = _CORNER[l] - middle
		if to_k.cross(q) < -1e-7 or q.cross(to_l) < -1e-7:
			continue
		var x: Vector2 = _crossings(ix, iz)[k]
		if x.x < 0.0:
			return _in_triangle(q, to_k, to_l, fan[2 + k], h[k], h[l])
		var to_x: Vector2 = x - middle
		if to_x.cross(q) < 0.0:
			return _in_triangle(q, to_k, to_x, fan[2 + k], h[k], h[k])
		return _in_triangle(q, to_x, to_l, fan[2 + l], h[l], h[l])
	return fan[2]


## The height at q in the triangle (0, a, b) with these heights at its corners.
static func _in_triangle(q: Vector2, a: Vector2, b: Vector2, h0: float, ha: float, hb: float) -> float:
	var area: float = a.cross(b)
	if absf(area) < 1e-9:
		return h0
	var wa: float = q.cross(b) / area
	var wb: float = a.cross(q) / area
	return h0 + wa * (ha - h0) + wb * (hb - h0)


## Whether every cell the box from `low` to `high` touches is flat (then the
## ground in it is all one height).
func is_flat_box(low: Vector2, high: Vector2) -> bool:
	return _box_sum(_sum_rough, low, high) == 0


## Whether some cell the box touches has a wall.
func has_walls_in(low: Vector2, high: Vector2) -> bool:
	return not walls.is_empty() and _box_sum(_sum_wall, low, high) > 0


func _box_sum(sums: PackedInt32Array, low: Vector2, high: Vector2) -> int:
	var x0: int = clampi(floori(low.x / CELL), 0, cells_x - 1)
	var z0: int = clampi(floori(low.y / CELL), 0, cells_z - 1)
	var x1: int = clampi(floori(high.x / CELL), 0, cells_x - 1) + 1
	var z1: int = clampi(floori(high.y / CELL), 0, cells_z - 1) + 1
	return sums[z1 * nodes_x + x1] - sums[z0 * nodes_x + x1] - sums[z1 * nodes_x + x0] + sums[z0 * nodes_x + x0]


## The highest ground in the box (or a little more).
func max_in(low: Vector2, high: Vector2) -> float:
	var size: float = CELL * TILE_CELLS
	var result: float = -INF
	for z: int in range(clampi(floori(low.y / size), 0, _tiles_z - 1), clampi(floori(high.y / size), 0, _tiles_z - 1) + 1):
		for x: int in range(clampi(floori(low.x / size), 0, _tiles_x - 1), clampi(floori(high.x / size), 0, _tiles_x - 1) + 1):
			result = maxf(result, _tile_max[z * _tiles_x + x])
	return result


## walk_length() of a short way between points whose heights are known.
func step_length(a: Vector2, b: Vector2, height_a: float, height_b: float) -> float:
	var length: float = a.distance_to(b)
	if length <= CELL + 1e-6:
		return sqrt(length * length + (height_b - height_a) * (height_b - height_a))
	return walk_length(a, b)


## The length of the straight way from a to b along the ground.
func walk_length(a: Vector2, b: Vector2) -> float:
	if is_flat_box(a.min(b), a.max(b)):
		return a.distance_to(b)
	var length: float = a.distance_to(b)
	var count: int = maxi(ceili(length / CELL), 1)
	var step: float = length / count
	var total: float = 0.0
	var before: float = height_at(a)
	for k: int in range(1, count + 1):
		var h: float = height_at(a.lerp(b, float(k) / count))
		total += sqrt(step * step + (h - before) * (h - before))
		before = h
	return total


## The lowest and highest ground on the straight way from a to b.
func walk_range(a: Vector2, b: Vector2) -> Vector2:
	var low: float = height_at(a)
	var high: float = low
	if is_flat_box(a.min(b), a.max(b)):
		return Vector2(low, high)
	var count: int = maxi(ceili(a.distance_to(b) / CELL), 1)
	for k: int in range(1, count + 1):
		var h: float = height_at(a.lerp(b, float(k) / count))
		low = minf(low, h)
		high = maxf(high, h)
	return Vector2(low, high)


# --- Walls -----------------------------------------------------------------


## No wall is closer to p than this (a lower bound).
func wall_distance(p: Vector2) -> float:
	var ix: int = clampi(floori(p.x / CELL), 0, cells_x - 1)
	var iz: int = clampi(floori(p.y / CELL), 0, cells_z - 1)
	return _wall_distance[iz * cells_x + ix]


## The walls that may come within `reach` of the box from `low` to `high`.
func walls_near(low: Vector2, high: Vector2, reach: float) -> Array[Wall]:
	var result: Array[Wall] = []
	var grow: Vector2 = Vector2(reach, reach)
	low -= grow
	high += grow
	if not has_walls_in(low, high):
		return result
	var size: float = CELL * TILE_CELLS
	for z: int in range(clampi(floori(low.y / size), 0, _tiles_z - 1), clampi(floori(high.y / size), 0, _tiles_z - 1) + 1):
		for x: int in range(clampi(floori(low.x / size), 0, _tiles_x - 1), clampi(floori(high.x / size), 0, _tiles_x - 1) + 1):
			for i: int in _tile_walls[z * _tiles_x + x]:
				var wall: Wall = walls[i]
				if maxf(wall.a.x, wall.b.x) < low.x or minf(wall.a.x, wall.b.x) > high.x:
					continue
				if maxf(wall.a.y, wall.b.y) < low.y or minf(wall.a.y, wall.b.y) > high.y:
					continue
				result.append(wall)
	return result


## How far the base centre p on a floor at height y can be from the nearest
## wall that rises above that floor (by more than `step`) with p on its low
## side; `cap` if none is nearer. For what a base would stick into.
func blocking_distance(p: Vector2, y: float, cap: float, step: float = MIN_STEP) -> float:
	if wall_distance(p) >= cap:
		return cap
	var best: float = cap
	cap = minf(cap, NEAR)
	for i: int in _cell_walls(p):
		if p.distance_to(_middles[i]) - CELL * 0.75 >= best:
			continue
		var wall: Wall = walls[i]
		var t: float = wall.along(p)
		var q: Vector2 = wall.a.lerp(wall.b, t)
		if (p - q).dot(wall.high) > 0.0 or wall.top_at(t) - y <= step or wall.rise_at(t) < MIN_STEP:
			continue
		best = minf(best, p.distance_to(q))
	return best


## Whether a base of `radius` may go straight from a to b on the ground as far
## as walls go: its centre crosses none, and it sticks into none that rises
## above the ground it is on.
func walk_clear(a: Vector2, b: Vector2, radius: float) -> bool:
	if walls.is_empty():
		return true
	var length: float = a.distance_to(b)
	var at: float = 0.0
	while true:
		var p: Vector2 = a.lerp(b, at / length) if length > 0.0 else a
		# Nothing in reach for this much of the way.
		var free: float = wall_distance(p) - radius
		if free >= length - at:
			return true
		if free > 0.1:
			at += free
			continue
		var end: float = minf(at + WALK_PART, length)
		if not _part_clear(p, a.lerp(b, end / length) if length > 0.0 else a, radius):
			return false
		if end >= length:
			return true
		at = end
	return true


func _part_clear(a: Vector2, b: Vector2, radius: float) -> bool:
	var d: Vector2 = b - a
	var dd: float = d.length_squared()
	var middle: Vector2 = (a + b) * 0.5
	var limit: float = radius + CELL * 0.75
	limit *= limit
	for i: int in _cell_walls(middle):
		var m: Vector2 = _middles[i]
		var along: float = clampf((m - a).dot(d) / dd, 0.0, 1.0) if dd > 0.0 else 0.0
		if m.distance_squared_to(a + d * along) >= limit:
			continue
		var wall: Wall = walls[i]
		var pair: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, wall.a, wall.b)
		var gap: float = pair[0].distance_to(pair[1])
		if gap >= radius - WALL_SLACK:
			continue
		var t: float = wall.along(pair[1])
		if wall.rise_at(t) < MIN_STEP:
			continue
		if gap < 1e-5:
			return false
		if (pair[0] - pair[1]).dot(wall.high) > 0.0:
			continue
		if wall.top_at(t) - height_at(pair[0]) > MIN_STEP:
			return false
	return true


## The walls that may come within NEAR of the point's cell.
func _cell_walls(p: Vector2) -> PackedInt32Array:
	var ix: int = clampi(floori(p.x / CELL), 0, cells_x - 1)
	var iz: int = clampi(floori(p.y / CELL), 0, cells_z - 1)
	var cell: int = iz * cells_x + ix
	if _wall_distance[cell] >= NEAR:
		return _NO_WALLS
	_lock.lock()
	var known: Variant = _near_walls.get(cell)
	if known == null:
		var found: PackedInt32Array = PackedInt32Array()
		var centre: Vector2 = Vector2(ix + 0.5, iz + 0.5) * CELL
		var reach: float = NEAR + CELL * 1.5
		var size: float = CELL * TILE_CELLS
		for z: int in range(clampi(floori((centre.y - reach) / size), 0, _tiles_z - 1), clampi(floori((centre.y + reach) / size), 0, _tiles_z - 1) + 1):
			for x: int in range(clampi(floori((centre.x - reach) / size), 0, _tiles_x - 1), clampi(floori((centre.x + reach) / size), 0, _tiles_x - 1) + 1):
				for i: int in _tile_walls[z * _tiles_x + x]:
					if _middles[i].distance_squared_to(centre) <= reach * reach:
						found.append(i)
		_near_walls[cell] = found
		known = found
	_lock.unlock()
	return known


## How far a base centre at p may move with no wall in its way, whatever the
## heights: the distance to the nearest edge it stands above, or to the
## nearest wall it stands below less the base radius. `cap` at most.
func freedom(p: Vector2, radius: float, cap: float) -> float:
	var rough: float = wall_distance(p)
	if rough - radius >= cap:
		return cap
	if rough + CELL * 2.0 + cap > NEAR - CELL:
		cap = minf(cap, maxf(NEAR - CELL * 2.0 - radius, 0.0))
	var best: float = maxf(cap, rough - radius)
	for i: int in _cell_walls(p):
		var wall: Wall = walls[i]
		var d: float = p.distance_to(_middles[i]) - CELL * 0.75
		if d - radius >= best:
			continue
		var t: float = wall.along(p)
		var q: Vector2 = wall.a.lerp(wall.b, t)
		d = p.distance_to(q)
		best = minf(best, d if (p - q).dot(wall.high) > 0.02 * d else d - radius)
	return best


## The walls the straight way from a to b crosses, in order: [share of the
## way, the step (positive: up)].
func crossings(a: Vector2, b: Vector2, near: Array[Wall] = []) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	var d: Vector2 = b - a
	for wall: Wall in (near if not near.is_empty() else walls_near(a.min(b), a.max(b), 0.0)):
		var e: Vector2 = wall.b - wall.a
		var area: float = d.cross(e)
		if absf(area) < 1e-12:
			continue
		var t: float = (wall.a - a).cross(e) / area
		var s: float = (wall.a - a).cross(d) / area
		# Half open, so a way through a joint counts one of the two parts.
		if t < 0.0 or t > 1.0 or s < 0.0 or s >= 1.0:
			continue
		var rise: float = wall.rise_at(s)
		if absf(rise) < MIN_STEP:
			continue
		result.append(Vector2(t, rise if d.dot(wall.high) > 0.0 else -rise))
	result.sort()
	return result


## The sum of the wall steps on the straight way from a to b: about 0 if they
## are on one floor.
func step_between(a: Vector2, b: Vector2, near: Array[Wall] = []) -> float:
	var total: float = 0.0
	for crossing: Vector2 in crossings(a, b, near):
		total += crossing.y
	return total


## Points of the sample disc, in base radii: 16 spread evenly and their
## mirror images, so a straight edge through the centre halves them exactly.
static var _disc: PackedVector2Array = PackedVector2Array()


static func disc_points() -> PackedVector2Array:
	if _disc.is_empty():
		var made: PackedVector2Array = PackedVector2Array()
		for k: int in 16:
			var p: Vector2 = Vector2.from_angle(PI * 0.5 + k * PI * (3.0 - sqrt(5.0)) * 0.5 + 0.1) * sqrt((k + 0.5) / 16.0)
			made.append(p)
			made.append(-p)
		_disc = made
	return _disc


## The walls within `radius` of p that drop away from it: edges of the floor
## p is on.
func edges_near(p: Vector2, radius: float) -> Array[Wall]:
	var result: Array[Wall] = []
	if wall_distance(p) >= radius:
		return result
	for i: int in _cell_walls(p):
		if p.distance_to(_middles[i]) - CELL * 0.75 >= radius:
			continue
		var wall: Wall = walls[i]
		var t: float = wall.along(p)
		var q: Vector2 = wall.a.lerp(wall.b, t)
		if p.distance_to(q) < radius and (p - q).dot(wall.high) > 0.0 and wall.rise_at(t) >= MIN_STEP:
			result.append(wall)
	return result


## Roughly how far inside its floor a base of `radius` at p on the ground is:
## the distance to the nearest edge, negative where less than half the base
## is on the floor, `radius` or more where all of it is.
func support_value(p: Vector2, radius: float) -> float:
	var edges: Array[Wall] = edges_near(p, radius)
	if edges.is_empty():
		return radius
	var nearest: float = INF
	var towards: Vector2 = Vector2.ZERO
	for wall: Wall in edges:
		var q: Vector2 = wall.a.lerp(wall.b, wall.along(p))
		if p.distance_to(q) < nearest:
			nearest = p.distance_to(q)
			towards = -wall.high
	# Half the base behind p, away from the nearest edge, with no edge in it.
	var half_clear: bool = true
	for wall: Wall in edges:
		for end: Vector2 in [wall.a, wall.b]:
			if (end - p).dot(towards) < -0.05 and p.distance_to(end) < radius:
				half_clear = false
	if half_clear:
		return nearest
	var share: float = support_share(p, radius)
	return nearest if share >= 0.5 else (share - 0.5) * radius


## The share of a base of `radius` at p that is over the floor p is on.
func support_share(p: Vector2, radius: float) -> float:
	if edges_near(p, radius).is_empty():
		return 1.0
	var near: Array[Wall] = walls_near(p, p, radius)
	var held: int = 0
	for q: Vector2 in disc_points():
		if step_between(p, p + q * radius, near) > -MIN_STEP:
			held += 1
	return held / float(disc_points().size())


## The up direction of the ground under a base of `radius` at p: the plane
## that fits the floor p is on best, round its rim.
func up_at(p: Vector2, radius: float) -> Vector3:
	var grow: Vector2 = Vector2(radius, radius)
	if is_flat_box(p - grow, p + grow):
		return Vector3.UP
	var near: Array[Wall] = walls_near(p, p, radius)
	var h0: float = height_at(p)
	var xx: float = 0.0
	var xz: float = 0.0
	var zz: float = 0.0
	var xh: float = 0.0
	var zh: float = 0.0
	for k: int in 16:
		var d: Vector2 = Vector2.from_angle(TAU * k / 8.0) * radius * (1.0 if k < 8 else 0.55)
		if not near.is_empty() and not crossings(p, p + d, near).is_empty():
			continue
		var h: float = height_at(p + d) - h0
		xx += d.x * d.x
		xz += d.x * d.y
		zz += d.y * d.y
		xh += d.x * h
		zh += d.y * h
	var det: float = xx * zz - xz * xz
	if det < 1e-9:
		return Vector3.UP
	var gx: float = (xh * zz - zh * xz) / det
	var gz: float = (zh * xx - xh * xz) / det
	return Vector3(-gx, 1.0, -gz).normalized()


# --- Sight -----------------------------------------------------------------


## Whether the ground is in the way of the straight line from p to q.
func blocks_segment(p: Vector3, q: Vector3) -> bool:
	if maxf(max_height - p.y, max_height - q.y) <= SIGHT_SLACK:
		return false
	var flat: float = Vector2(q.x - p.x, q.z - p.z).length()
	var size: float = CELL * TILE_CELLS
	var count: int = maxi(ceili(flat / (size * 0.5)), 1)
	for k: int in count:
		var t0: float = float(k) / count
		var t1: float = float(k + 1) / count
		var a: Vector3 = p.lerp(q, t0)
		var b: Vector3 = p.lerp(q, t1)
		var low: float = minf(a.y, b.y)
		if low >= max_height - SIGHT_SLACK:
			continue
		var highest: float = maxf(_tile_at(a), _tile_at(b))
		if absf(a.x - b.x) > 0.0 and absf(a.z - b.z) > 0.0:
			highest = maxf(highest, maxf(_tile_at(Vector3(a.x, 0, b.z)), _tile_at(Vector3(b.x, 0, a.z))))
		if low >= highest - SIGHT_SLACK:
			continue
		var fine: int = maxi(ceili(flat / count / SIGHT_STEP), 1)
		for j: int in fine + 1:
			var s: Vector3 = a.lerp(b, float(j) / fine)
			if s.y < highest - SIGHT_SLACK and s.y < height_at(Vector2(s.x, s.z)) - SIGHT_SLACK:
				return true
	return false


func _tile_at(p: Vector3) -> float:
	var size: float = CELL * TILE_CELLS
	return _tile_max[clampi(floori(p.z / size), 0, _tiles_z - 1) * _tiles_x + clampi(floori(p.x / size), 0, _tiles_x - 1)]


## Where a ray from `origin` (unit `direction`) first meets the ground over
## the table: the distance along it, or INF.
func ray_distance(origin: Vector3, direction: Vector3) -> float:
	var far: Vector2 = Vector2(cells_x, cells_z) * CELL
	var t0: float = 0.0
	var t1: float = 1000.0
	for axis: int in [0, 2]:
		var limit: float = far.x if axis == 0 else far.y
		if absf(direction[axis]) < 1e-9:
			if origin[axis] < 0.0 or origin[axis] > limit:
				return INF
			continue
		var ta: float = -origin[axis] / direction[axis]
		var tb: float = (limit - origin[axis]) / direction[axis]
		t0 = maxf(t0, minf(ta, tb))
		t1 = minf(t1, maxf(ta, tb))
	if direction.y < -1e-9:
		t0 = maxf(t0, (max_height - origin.y) / direction.y)
		t1 = minf(t1, (min_height - origin.y) / direction.y + 0.01)
	elif origin.y > max_height:
		return INF
	if t0 >= t1:
		return INF
	var step: float = 0.1
	var t: float = t0
	while t <= t1 + step:
		var p: Vector3 = origin + direction * minf(t, t1)
		if p.y <= height_at(Vector2(p.x, p.z)):
			var low: float = maxf(t - step, 0.0)
			var high: float = minf(t, t1)
			for _i: int in 12:
				var middle: float = (low + high) * 0.5
				var m: Vector3 = origin + direction * middle
				if m.y <= height_at(Vector2(m.x, m.z)):
					high = middle
				else:
					low = middle
			return high
		t += step
	return INF


# --- For trench walls (brief 021b) ------------------------------------------


## The smoothed outlines of the trenches: each a chain of wall parts joined
## end to end, with the trench on the same side all the way. Per chain:
## "points" (PackedVector2Array), "closed" (the last point joins the first),
## and per part between two points "styles" (Style), and per point "tops" and
## "floors" (heights). Only walls of trench cells are in it; a bank's edge is
## a slope, so it has no outline here. With `ramps` the walls beside ramps are
## in it too ("marks" has the whole cell mark of each part). Only the cells in
## `cells` are looked at, all of them by default. Needs no index().
func trench_outlines(ramps: bool = false, cells: Rect2i = Rect2i(0, 0, 100000, 100000)) -> Array[Dictionary]:
	var starts: Dictionary[Vector2i, PackedInt32Array] = {}
	var parts: Array[Wall] = []
	cells = cells.intersection(Rect2i(0, 0, cells_x, cells_z))
	var found: Array[Wall] = []
	for iz: int in range(cells.position.y, cells.end.y):
		for ix: int in range(cells.position.x, cells.end.x):
			var cell: int = iz * cells_x + ix
			var mark: int = marks[cell]
			if mark == 0 or not _fans.has(cell) or (not ramps and (mark & STYLE_MASK == 0 or mark & RAMP != 0)):
				continue
			_add_walls(ix, iz, found)
	for wall: Wall in found:
		# Every part runs with its high side on the same hand.
		if Vector2(wall.b.y - wall.a.y, wall.a.x - wall.b.x).dot(wall.high) < 0.0:
			var turned: Wall = Wall.new()
			turned.a = wall.b
			turned.b = wall.a
			turned.high = wall.high
			turned.top_a = wall.top_b
			turned.top_b = wall.top_a
			turned.low_a = wall.low_b
			turned.low_b = wall.low_a
			turned.cell = wall.cell
			wall = turned
		var key: Vector2i = _point_key(wall.a)
		if not starts.has(key):
			starts[key] = PackedInt32Array()
		starts[key].append(parts.size())
		parts.append(wall)
	var ends: Dictionary[Vector2i, bool] = {}
	for wall: Wall in parts:
		ends[_point_key(wall.b)] = true
	var used: PackedByteArray = PackedByteArray()
	used.resize(parts.size())
	var result: Array[Dictionary] = []
	# Open chains first, from parts nothing runs into; then the closed ones.
	for closed: int in 2:
		for first: int in parts.size():
			if used[first] == 1 or (closed == 0 and ends.has(_point_key(parts[first].a))):
				continue
			var points: PackedVector2Array = PackedVector2Array([parts[first].a])
			var tops: PackedFloat32Array = PackedFloat32Array([parts[first].top_a])
			var floors: PackedFloat32Array = PackedFloat32Array([parts[first].low_a])
			var styles: PackedByteArray = PackedByteArray()
			var cell_marks: PackedByteArray = PackedByteArray()
			var at: int = first
			while at != -1:
				used[at] = 1
				var wall: Wall = parts[at]
				points.append(wall.b)
				tops.append(wall.top_b)
				floors.append(wall.low_b)
				styles.append(marks[wall.cell] & STYLE_MASK)
				cell_marks.append(marks[wall.cell])
				at = -1
				for next: int in starts.get(_point_key(wall.b), PackedInt32Array()):
					if used[next] == 0:
						at = next
						break
			var loops: bool = points.size() > 3 and _point_key(points[points.size() - 1]) == _point_key(points[0])
			if loops:
				points.remove_at(points.size() - 1)
				tops.remove_at(tops.size() - 1)
				floors.remove_at(floors.size() - 1)
			result.append({"points": points, "closed": loops, "styles": styles, "marks": cell_marks, "tops": tops, "floors": floors})
	return result


static func _point_key(p: Vector2) -> Vector2i:
	return Vector2i((p * 1000.0).round())

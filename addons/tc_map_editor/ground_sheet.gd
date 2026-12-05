@tool
class_name GroundSheet
extends RefCounted
## The shaped ground of a map scene and the brushes that paint it (brief 021).
## It keeps two heights per corner: `base`, the land, and `heights`, what is
## there after trenches and ramps were cut into it. Raise, lower, smooth,
## flatten, set height and mound shape the land; trench and ramp only change
## `heights`, so Erase can put the land back. On a corner that is cut, the
## land brushes change only `heights` (a mound leaves it alone).
##
## A stroke: begin(), then dab() or drag_to() any number of times, then end(),
## which gives its Patch for undo. A line (brief 021c): line_begin(), then
## line_to() as often as the mouse moves, then end() or cancel(); a ramp:
## ramp_begin(), ramp_to() with a ramp_plan(), then end() or cancel(). Works
## without the editor's window.
##
## It also keeps the hand-placed duckboard runs (brief 021c, ruling 3): drawing
## only, stored with the ground in the scene and under "trench" in the map.

const STEP: float = Ground.HEIGHT_STEP
enum Brush { NONE, RAISE, LOWER, SMOOTH, FLATTEN, SET, TRENCH, ERASE, MOUND, RAMP, NO_DUCKBOARD, DUCKBOARD, DUCKBOARD_RUN }
const BRUSH_NAMES: Array[String] = ["Off", "Raise", "Lower", "Smooth", "Flatten", "Set height", "Trench", "Erase trench or ramp", "Mound", "Ramp", "Remove duckboards", "Add duckboards", "Duckboard run"]
## The brushes that can be drawn as lines.
const LINE_BRUSHES: Array[Brush] = [Brush.TRENCH, Brush.ERASE, Brush.MOUND, Brush.DUCKBOARD_RUN]
## Raise and lower at full strength, inches a second.
const RAISE_SPEED: float = 4.0
## How fast the other land brushes work at full strength, shares a second.
const BLEND_SPEED: float = 8.0
const BANK_SLOPE: float = 45.0
## Snapping (brief 021c): line ends land on a trench's middle line this near, inches.
const SNAP_REACH: float = 1.0
## Wider cuts than this are not a trench to snap onto.
const SNAP_MAX_WIDTH: float = 6.5
## A corner cut deeper than this is in a trench.
const CUT_MIN: float = 0.3
## A ramp's top snaps onto the edge of the ground above this near, inches.
const EDGE_SNAP: float = 1.0
## Steeper than a wall over this much ground beyond a ramp's end.
const WALL_STEP: float = 0.69
## Freehand duckboard runs keep a point this often, inches.
const RUN_STEP: float = 0.5
const RUN_REACH: float = TrenchLayout.RUN_WIDTH / 2.0 + 0.5


## What one stroke changed: a rectangle of corners before and after.
class Patch:
	extends RefCounted
	var corners: Rect2i
	var cells: Rect2i
	var heights: Array[PackedFloat32Array] = []
	var base: Array[PackedFloat32Array] = []
	var marks: Array[PackedByteArray] = []
	## The duckboard runs before and after, or empty if they did not change.
	var runs: Array = []


# The brush's settings.
var brush: Brush = Brush.NONE
var radius: float = 2.0
var strength: float = 0.5
var soft: float = 0.7
var set_height: float = 1.0
var trench_width: float = 2.7
var trench_depth: float = 2.0
var style: Ground.Style = Ground.Style.BOARD
var mound_width: float = 6.0
var mound_height: float = 2.0
## Degrees, of its steepest part.
var mound_steepness: float = 35.0
## Lines: how round their corners are, inches (0: sharp).
var corner_radius: float = 0.0

var ground: Ground
var base: PackedFloat32Array
## Hand-placed duckboard runs, each a line of points on the table.
var runs: Array[PackedVector2Array] = []

var _before: PackedFloat32Array
var _before_base: PackedFloat32Array
var _before_marks: PackedByteArray
var _touched: Rect2i = Rect2i()
var _last: Vector2
var _start: Vector2
var _level: float = 0.0
var _active: bool = false
var _before_runs: Array[PackedVector2Array] = []
## The run being drawn, an index into runs.
var _run: int = -1
# A line: its corners laid for good so far, the ground with only those, and the
# corners the part that follows the mouse was laid over.
var _line_fixed: PackedVector2Array = PackedVector2Array()
var _fixed_heights: PackedFloat32Array
var _fixed_base: PackedFloat32Array
var _fixed_marks: PackedByteArray
var _float_box: Rect2i = Rect2i()


func _init(width: float, depth: float, heights: PackedFloat32Array = PackedFloat32Array(), marks: PackedByteArray = PackedByteArray(), p_base: PackedFloat32Array = PackedFloat32Array()) -> void:
	ground = Ground.new(width, depth, heights, marks)
	base = p_base.duplicate() if p_base.size() == ground.heights.size() else ground.heights.duplicate()


## Nothing shaped and nothing marked: the map needs no ground.
func is_blank() -> bool:
	if not runs.is_empty():
		return false
	for h: float in ground.heights:
		if h != 0.0:
			return false
	for h: float in base:
		if h != 0.0:
			return false
	for mark: int in ground.marks:
		if mark != 0:
			return false
	return true


## For the scene file: the ground's own data and, where cuts were made, the land.
func to_data() -> Dictionary:
	if is_blank():
		return {}
	var data: Dictionary = ground.to_data()
	if base != ground.heights:
		data["base"] = Ground.new(_width(), _depth(), base).to_data()["heights"]
	if not runs.is_empty():
		data["runs"] = runs_to_data(runs)
	return data


## Duckboard runs as JSON: lists of [x, z] points, to the hundredth.
static func runs_to_data(lines: Array[PackedVector2Array]) -> Array:
	var out: Array = []
	for line: PackedVector2Array in lines:
		var points: Array = []
		for p: Vector2 in line:
			points.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01)])
		out.append(points)
	return out


## The sheet in scene data, fitted to the table's size (new land is flat at
## 0), or null if it cannot be read.
static func from_data(data: Dictionary, width: float, depth: float) -> GroundSheet:
	var size: Array = data.get("size", [0, 0])
	if size.size() != 2:
		return null
	var w: float = (int(size[0]) - 1) * Ground.CELL
	var d: float = (int(size[1]) - 1) * Ground.CELL
	var plain: Dictionary = data.duplicate()
	plain.erase("base")
	plain.erase("runs")
	var lines: Variant = GameMap._parse_runs(data.get("runs", []))
	if lines == null:
		return null
	var problems: PackedStringArray = PackedStringArray()
	var sheet: Dictionary = Ground.parse_sheet(plain, w, d, "ground", problems)
	if sheet.is_empty():
		return null
	var land: PackedFloat32Array = sheet["heights"]
	if data.has("base"):
		plain["heights"] = data["base"]
		var other: Dictionary = Ground.parse_sheet(plain, w, d, "ground", problems)
		if other.is_empty():
			return null
		land = other["heights"]
	var made: GroundSheet = _fitted(w, d, sheet["heights"], sheet["marks"], land, width, depth)
	made.runs = lines
	return made


## This sheet cut or grown to another table size.
func fitted(width: float, depth: float) -> GroundSheet:
	var made: GroundSheet = _fitted(_width(), _depth(), ground.heights, ground.marks, base, width, depth)
	made.runs = runs
	return made


static func _fitted(w: float, d: float, heights: PackedFloat32Array, marks: PackedByteArray, land: PackedFloat32Array, width: float, depth: float) -> GroundSheet:
	var old_x: int = roundi(w / Ground.CELL)
	var old_z: int = roundi(d / Ground.CELL)
	var new_x: int = maxi(ceili(width / Ground.CELL - 0.001), 1)
	var new_z: int = maxi(ceili(depth / Ground.CELL - 0.001), 1)
	if old_x == new_x and old_z == new_z:
		return GroundSheet.new(width, depth, heights, marks, land)
	var h: PackedFloat32Array = PackedFloat32Array()
	var b: PackedFloat32Array = PackedFloat32Array()
	h.resize((new_x + 1) * (new_z + 1))
	b.resize(h.size())
	var m: PackedByteArray = PackedByteArray()
	m.resize(new_x * new_z)
	for iz: int in mini(old_z, new_z) + 1:
		for ix: int in mini(old_x, new_x) + 1:
			h[iz * (new_x + 1) + ix] = heights[iz * (old_x + 1) + ix]
			b[iz * (new_x + 1) + ix] = land[iz * (old_x + 1) + ix]
			if ix < mini(old_x, new_x) and iz < mini(old_z, new_z):
				m[iz * new_x + ix] = marks[iz * old_x + ix]
	return GroundSheet.new(width, depth, h, m, b)


func _width() -> float:
	return ground.cells_x * Ground.CELL


func _depth() -> float:
	return ground.cells_z * Ground.CELL


# --- Strokes --------------------------------------------------------------


## How far from its middle the brush reaches.
func reach() -> float:
	match brush:
		Brush.TRENCH:
			return trench_width / 2.0 + (trench_depth if style == Ground.Style.BANK else 0.0)
		Brush.RAMP:
			return trench_width / 2.0
		Brush.ERASE, Brush.NO_DUCKBOARD, Brush.DUCKBOARD:
			return maxf(radius, 0.25)
		Brush.MOUND:
			return mound_width / 2.0
		Brush.DUCKBOARD_RUN:
			return TrenchLayout.RUN_WIDTH / 2.0
	return radius


func begin(at: Vector2) -> Rect2i:
	_snapshot()
	_start = at
	_last = at
	_level = ground.height_at(at)
	if brush == Brush.DUCKBOARD_RUN:
		runs.append(PackedVector2Array([at]))
		_run = runs.size() - 1
	return drag_to(at)


func _snapshot() -> void:
	_before = ground.heights.duplicate()
	_before_base = base.duplicate()
	_before_marks = ground.marks.duplicate()
	_before_runs = _copy_runs(runs)
	_touched = Rect2i()
	_active = true
	_run = -1


static func _copy_runs(lines: Array[PackedVector2Array]) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for line: PackedVector2Array in lines:
		out.append(line.duplicate())
	return out


## The land brushes, held still for `seconds` (Shift swaps raise and lower).
## Returns the cells whose shape changed.
func dab(at: Vector2, seconds: float, swap: bool = false) -> Rect2i:
	var kind: Brush = brush
	if swap and (kind == Brush.RAISE or kind == Brush.LOWER):
		kind = Brush.LOWER if kind == Brush.RAISE else Brush.RAISE
	if not kind in [Brush.RAISE, Brush.LOWER, Brush.SMOOTH, Brush.FLATTEN, Brush.SET]:
		return Rect2i()
	var box: Rect2i = _corners_near(at, at, radius)
	var old: PackedFloat32Array = ground.heights
	if kind == Brush.SMOOTH:
		old = ground.heights.duplicate()
	var blend: float = 1.0 - exp(-BLEND_SPEED * strength * seconds)
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			var away: float = Vector2(ix, iz).distance_to(at / Ground.CELL) * Ground.CELL
			if away > radius:
				continue
			var weight: float = 1.0 - smoothstep(radius * (1.0 - soft), radius + 0.001, away) if soft > 0.0 else 1.0
			var h: float = old[ground.node(ix, iz)]
			match kind:
				Brush.RAISE:
					h += RAISE_SPEED * strength * seconds * weight
				Brush.LOWER:
					h -= RAISE_SPEED * strength * seconds * weight
				Brush.FLATTEN:
					h = lerpf(h, _level, blend * weight)
				Brush.SET:
					h = lerpf(h, set_height, blend * weight)
				Brush.SMOOTH:
					h = lerpf(h, _mean(old, ix, iz), blend * weight)
			_shape(ix, iz, h)
	return _changed(box)


## The brushes that are dragged: paints from the last point to `at`.
func drag_to(at: Vector2) -> Rect2i:
	var from: Vector2 = _last
	_last = at
	match brush:
		Brush.TRENCH, Brush.ERASE, Brush.MOUND:
			return _changed(_paint(from, at))
		Brush.RAMP:
			return _lay_ramp(at)
		Brush.NO_DUCKBOARD, Brush.DUCKBOARD:
			return _changed(_set_duckboards(from, at))
		Brush.DUCKBOARD_RUN:
			return _extend_run(at)
	return Rect2i()


## The corners a trench, erase or mound brush changed going from a to b.
func _paint(a: Vector2, b: Vector2) -> Rect2i:
	match brush:
		Brush.TRENCH:
			return _dig(a, b)
		Brush.ERASE:
			return _erase(a, b)
		Brush.MOUND:
			return _heap(a, b)
	return Rect2i()


## Ends the stroke: its Patch, or null if nothing changed.
func end() -> Patch:
	_active = false
	if _run >= 0 and _run < runs.size() and _length(runs[_run]) < RUN_STEP:
		runs.remove_at(_run)
	_run = -1
	if not _touched.has_area():
		return null
	var all: Rect2i = Rect2i(0, 0, ground.cells_x, ground.cells_z)
	var patch: Patch = Patch.new()
	patch.corners = _touched
	patch.cells = _touched.grow_individual(1, 1, 0, 0).intersection(all)
	# Heights end up in whole steps, as they are stored.
	for iz: int in range(_touched.position.y, _touched.end.y):
		for ix: int in range(_touched.position.x, _touched.end.x):
			var n: int = ground.node(ix, iz)
			ground.heights[n] = snappedf(ground.heights[n], STEP)
			base[n] = snappedf(base[n], STEP)
	ground.set_region(_touched)
	patch.heights = [_cut(_before, _touched), _cut(ground.heights, _touched)]
	patch.base = [_cut(_before_base, _touched), _cut(base, _touched)]
	patch.marks = [_cut_marks(_before_marks, patch.cells), _cut_marks(ground.marks, patch.cells)]
	if runs != _before_runs:
		patch.runs = [_before_runs, _copy_runs(runs)]
	if patch.heights[0] == patch.heights[1] and patch.base[0] == patch.base[1] and patch.marks[0] == patch.marks[1] and patch.runs.is_empty():
		return null
	return patch


## Puts everything back as it was before the stroke or line; the cells to draw again.
func cancel() -> Rect2i:
	if not _active:
		return Rect2i()
	_active = false
	_run = -1
	runs = _before_runs
	var box: Rect2i = _restore(_touched, _before, _before_base, _before_marks)
	var cells: Rect2i = ground.set_region(box) if box.has_area() else Rect2i()
	_touched = Rect2i()
	return cells


## Puts a patch's before (0) or after (1) in place.
func put(patch: Patch, which: int) -> Rect2i:
	var at: int = 0
	for iz: int in range(patch.corners.position.y, patch.corners.end.y):
		for ix: int in range(patch.corners.position.x, patch.corners.end.x):
			var n: int = ground.node(ix, iz)
			ground.heights[n] = patch.heights[which][at]
			base[n] = patch.base[which][at]
			at += 1
	at = 0
	for iz: int in range(patch.cells.position.y, patch.cells.end.y):
		for ix: int in range(patch.cells.position.x, patch.cells.end.x):
			ground.marks[iz * ground.cells_x + ix] = patch.marks[which][at]
			at += 1
	return ground.set_region(patch.corners)


func _cut(values: PackedFloat32Array, box: Rect2i) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	for iz: int in range(box.position.y, box.end.y):
		out.append_array(values.slice(ground.node(box.position.x, iz), ground.node(box.end.x, iz)))
	return out


func _cut_marks(values: PackedByteArray, box: Rect2i) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	for iz: int in range(box.position.y, box.end.y):
		out.append_array(values.slice(iz * ground.cells_x + box.position.x, iz * ground.cells_x + box.end.x))
	return out


## The corners within `far` of the box round a and b.
func _corners_near(a: Vector2, b: Vector2, far: float) -> Rect2i:
	var low: Vector2 = (a.min(b) - Vector2(far, far)) / Ground.CELL
	var high: Vector2 = (a.max(b) + Vector2(far, far)) / Ground.CELL
	var box: Rect2i = Rect2i(ceili(low.x), ceili(low.y), 0, 0)
	box.end = Vector2i(floori(high.x) + 1, floori(high.y) + 1)
	return box.intersection(Rect2i(0, 0, ground.nodes_x, ground.nodes_z))


func _changed(box: Rect2i) -> Rect2i:
	if not box.has_area():
		return Rect2i()
	_touched = _touched.merge(box) if _touched.has_area() else box
	return ground.set_region(box)


## Like _changed() for what changes only the drawing (duckboard runs).
func _touch(box: Rect2i) -> Rect2i:
	if not box.has_area():
		return Rect2i()
	_touched = _touched.merge(box) if _touched.has_area() else box
	return box.grow_individual(1, 1, 0, 0).intersection(Rect2i(0, 0, ground.cells_x, ground.cells_z))


static func _merge(a: Rect2i, b: Rect2i) -> Rect2i:
	if not a.has_area():
		return b
	if not b.has_area():
		return a
	return a.merge(b)


## Copies the corners in `box` (and their cells' marks) from saved arrays; the box.
func _restore(box: Rect2i, heights: PackedFloat32Array, land: PackedFloat32Array, marks: PackedByteArray) -> Rect2i:
	if not box.has_area():
		return Rect2i()
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			var n: int = ground.node(ix, iz)
			ground.heights[n] = heights[n]
			base[n] = land[n]
	var cells: Rect2i = box.grow_individual(1, 1, 0, 0).intersection(Rect2i(0, 0, ground.cells_x, ground.cells_z))
	for iz: int in range(cells.position.y, cells.end.y):
		for ix: int in range(cells.position.x, cells.end.x):
			ground.marks[iz * ground.cells_x + ix] = marks[iz * ground.cells_x + ix]
	return box


func _is_cut(n: int) -> bool:
	return ground.heights[n] != base[n]


## A land brush's new height of a corner.
func _shape(ix: int, iz: int, h: float) -> void:
	var n: int = ground.node(ix, iz)
	h = clampf(h, -Ground.MAX_HEIGHT, Ground.MAX_HEIGHT)
	if not _is_cut(n):
		base[n] = h
		ground.heights[n] = base[n]
	else:
		ground.heights[n] = h


func _mean(values: PackedFloat32Array, ix: int, iz: int) -> float:
	var sum: float = 0.0
	var count: int = 0
	for dz: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var x: int = ix + dx
			var z: int = iz + dz
			if x >= 0 and z >= 0 and x < ground.nodes_x and z < ground.nodes_z:
				sum += values[ground.node(x, z)]
				count += 1
	return sum / count


static func _distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


## Marks the cells round a corner.
func _mark(ix: int, iz: int, mark: int) -> void:
	for dz: int in [-1, 0]:
		for dx: int in [-1, 0]:
			var x: int = ix + dx
			var z: int = iz + dz
			if x >= 0 and z >= 0 and x < ground.cells_x and z < ground.cells_z:
				ground.marks[z * ground.cells_x + x] = mark


func _dig(a: Vector2, b: Vector2) -> Rect2i:
	var half: float = trench_width / 2.0
	var bank: bool = style == Ground.Style.BANK
	var box: Rect2i = _corners_near(a, b, reach())
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			var n: int = ground.node(ix, iz)
			var away: float = _distance(Vector2(ix, iz) * Ground.CELL, a, b)
			if away <= half:
				ground.heights[n] = maxf(base[n] - trench_depth, -Ground.MAX_HEIGHT)
				_mark(ix, iz, style)
			elif bank and away < half + trench_depth:
				var h: float = base[n] - trench_depth + (away - half) * tan(deg_to_rad(BANK_SLOPE))
				if h < ground.heights[n]:
					ground.heights[n] = h
					_mark(ix, iz, style)
	return box


func _erase(a: Vector2, b: Vector2) -> Rect2i:
	var box: Rect2i = _corners_near(a, b, reach())
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			if _distance(Vector2(ix, iz) * Ground.CELL, a, b) <= reach():
				var n: int = ground.node(ix, iz)
				ground.heights[n] = base[n]
	# A cell with no cut corner left is open ground again.
	for iz: int in range(maxi(box.position.y - 1, 0), mini(box.end.y, ground.cells_z)):
		for ix: int in range(maxi(box.position.x - 1, 0), mini(box.end.x, ground.cells_x)):
			var n: int = ground.node(ix, iz)
			if not (_is_cut(n) or _is_cut(n + 1) or _is_cut(n + ground.nodes_x) or _is_cut(n + ground.nodes_x + 1)):
				ground.marks[iz * ground.cells_x + ix] = 0
	return box


func _heap(a: Vector2, b: Vector2) -> Rect2i:
	var half: float = mound_width / 2.0
	var steep: float = tan(deg_to_rad(mound_steepness))
	# The rounded side's steepest part is 1.5 times its mean slope.
	var top: float = minf(mound_height, half * steep / 1.5)
	var run: float = maxf(1.5 * top / steep, 0.001)
	var box: Rect2i = _corners_near(a, b, half)
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			var away: float = _distance(Vector2(ix, iz) * Ground.CELL, a, b)
			if away >= half:
				continue
			var n: int = ground.node(ix, iz)
			var h: float = minf(maxf(base[n], _before_base[n] + top * smoothstep(0.0, 1.0, (half - away) / run)), Ground.MAX_HEIGHT)
			if not _is_cut(n):
				base[n] = h
				ground.heights[n] = base[n]
			else:
				base[n] = h
	return box


## The ramp from where the stroke began to `at`, laid anew each time.
func _lay_ramp(at: Vector2) -> Rect2i:
	return _lay_ramp_from(_start, at, _level, _height_before(at))


## A ramp from `foot` (at height `low`) to `top` (at `high`), as wide as a
## trench; the one laid before in this stroke is taken away first.
func _lay_ramp_from(foot: Vector2, top: Vector2, low: float, high: float) -> Rect2i:
	var old: Rect2i = _touched
	for iz: int in range(old.position.y, old.end.y):
		for ix: int in range(old.position.x, old.end.x):
			var n: int = ground.node(ix, iz)
			ground.heights[n] = _before[n]
	ground.marks = _before_marks.duplicate()
	var half: float = trench_width / 2.0
	var length: float = foot.distance_to(top)
	var box: Rect2i = old
	if length >= 0.5:
		var along: Vector2 = (top - foot) / length
		box = _corners_near(foot, top, half + Ground.CELL)
		for iz: int in range(box.position.y, box.end.y):
			for ix: int in range(box.position.x, box.end.x):
				var d: Vector2 = Vector2(ix, iz) * Ground.CELL - foot
				var t: float = d.dot(along)
				if absf(d.cross(along)) > half or t < -Ground.CELL * 0.75 or t > length + Ground.CELL * 0.75:
					continue
				var n: int = ground.node(ix, iz)
				ground.heights[n] = lerpf(low, high, clampf(t / length, 0.0, 1.0))
				for dz: int in [-1, 0]:
					for dx: int in [-1, 0]:
						var x: int = ix + dx
						var z: int = iz + dz
						if x >= 0 and z >= 0 and x < ground.cells_x and z < ground.cells_z:
							ground.marks[z * ground.cells_x + x] |= Ground.RAMP
		if old.has_area():
			box = box.merge(old)
	return _changed(box)


## Takes the planks off the trench cells in reach, or puts them back. Taking
## them off also takes away the hand-placed runs it touches.
func _set_duckboards(a: Vector2, b: Vector2) -> Rect2i:
	var box: Rect2i = _corners_near(a, b, reach())
	if brush == Brush.NO_DUCKBOARD:
		for k: int in range(runs.size() - 1, -1, -1):
			if _line_distance(runs[k], a, b) <= reach() + 0.5:
				box = _merge(box, _line_box(runs[k], 0))
				runs.remove_at(k)
	for iz: int in range(box.position.y, mini(box.end.y, ground.cells_z)):
		for ix: int in range(box.position.x, mini(box.end.x, ground.cells_x)):
			var cell: int = iz * ground.cells_x + ix
			if ground.marks[cell] == 0 or _distance(Vector2(ix + 0.5, iz + 0.5) * Ground.CELL, a, b) > reach():
				continue
			if brush == Brush.NO_DUCKBOARD:
				ground.marks[cell] |= Ground.NO_DUCKBOARD
			else:
				ground.marks[cell] &= ~Ground.NO_DUCKBOARD
	return box


## The ground's height at p when the stroke began, at the nearest corner.
func _height_before(p: Vector2) -> float:
	var ix: int = clampi(roundi(p.x / Ground.CELL), 0, ground.cells_x)
	var iz: int = clampi(roundi(p.y / Ground.CELL), 0, ground.cells_z)
	return _before[ground.node(ix, iz)]


# --- Duckboard runs ---------------------------------------------------------


## A freehand run goes on to `at`.
func _extend_run(at: Vector2) -> Rect2i:
	if _run < 0 or _run >= runs.size():
		return Rect2i()
	var line: PackedVector2Array = runs[_run]
	var last: Vector2 = line[line.size() - 1]
	if line.size() > 1 and last.distance_to(at) < RUN_STEP:
		return Rect2i()
	line.append(at)
	runs[_run] = line
	return _touch(_corners_near(last, at, RUN_REACH))


## The corners within reach of a run's points from `from` on.
func _line_box(line: PackedVector2Array, from: int) -> Rect2i:
	var box: Rect2i = Rect2i()
	for k: int in range(maxi(from, 0), line.size()):
		box = _merge(box, _corners_near(line[maxi(k - 1, 0)], line[k], RUN_REACH))
	return box


static func _length(line: PackedVector2Array) -> float:
	var total: float = 0.0
	for k: int in line.size() - 1:
		total += line[k].distance_to(line[k + 1])
	return total


## How near a line of points comes to the segment a-b.
static func _line_distance(line: PackedVector2Array, a: Vector2, b: Vector2) -> float:
	var best: float = INF
	for k: int in line.size():
		var p: Vector2 = line[k]
		var q: Vector2 = line[mini(k + 1, line.size() - 1)]
		var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a, b, p, q)
		best = minf(best, near[0].distance_to(near[1]))
	return best


# --- Lines (brief 021c) -----------------------------------------------------


## Starts a line with the brush; then line_to() as the mouse moves.
func line_begin() -> void:
	_snapshot()
	_line_fixed = PackedVector2Array()
	_fixed_heights = ground.heights.duplicate()
	_fixed_base = base.duplicate()
	_fixed_marks = ground.marks.duplicate()
	_float_box = Rect2i()
	if brush == Brush.DUCKBOARD_RUN:
		runs.append(PackedVector2Array())
		_run = runs.size() - 1


## Lays the line through `points`: the corners so far, then where it goes on
## to (the mouse). The part up to the last corner but one is laid once; only
## the rest is laid again as the mouse moves. Returns the cells to draw again.
func line_to(points: PackedVector2Array) -> Rect2i:
	if points.is_empty():
		return Rect2i()
	if brush == Brush.DUCKBOARD_RUN:
		return _run_to(line_path(points, corner_radius))
	var fixed: PackedVector2Array = points.slice(0, points.size() - 1)
	var box: Rect2i = Rect2i()
	if fixed != _line_fixed:
		var from: int = 0
		if fixed.size() == _line_fixed.size() + 1 and fixed.slice(0, _line_fixed.size()) == _line_fixed:
			box = _restore(_float_box, _fixed_heights, _fixed_base, _fixed_marks)
			from = maxi(_line_fixed.size() - 1, 0)
		else:
			box = _restore(_touched, _before, _before_base, _before_marks)
		for k: int in range(from, fixed.size() - 1):
			box = _merge(box, _lay_piece(line_piece(points, corner_radius, k)))
		_fixed_heights = ground.heights.duplicate()
		_fixed_base = base.duplicate()
		_fixed_marks = ground.marks.duplicate()
		_line_fixed = fixed
	else:
		box = _restore(_float_box, _fixed_heights, _fixed_base, _fixed_marks)
	_float_box = Rect2i()
	for k: int in range(maxi(fixed.size() - 1, 0), points.size()):
		_float_box = _merge(_float_box, _lay_piece(line_piece(points, corner_radius, k)))
	return _changed(_merge(box, _float_box))


func _lay_piece(piece: PackedVector2Array) -> Rect2i:
	var box: Rect2i = Rect2i()
	for k: int in piece.size() - 1:
		box = _merge(box, _paint(piece[k], piece[k + 1]))
	if piece.size() == 1:
		box = _paint(piece[0], piece[0])
	return box


## The run being drawn is now `path`; only the cells near where it changed
## are drawn again (its planks are spaced from its start).
func _run_to(path: PackedVector2Array) -> Rect2i:
	if _run < 0 or _run >= runs.size():
		return Rect2i()
	var old: PackedVector2Array = runs[_run]
	var same: int = 0
	while same < mini(old.size(), path.size()) and old[same] == path[same]:
		same += 1
	runs[_run] = path
	return _touch(_merge(_line_box(old, same), _line_box(path, same)))


## The whole line through `points`, its corners rounded to `radius`.
static func line_path(points: PackedVector2Array, radius: float) -> PackedVector2Array:
	var path: PackedVector2Array = PackedVector2Array()
	for k: int in points.size():
		for p: Vector2 in line_piece(points, radius, k):
			if path.is_empty() or not path[path.size() - 1].is_equal_approx(p):
				path.append(p)
	return path


## Piece k of the line through `points`: from halfway along the part before
## corner k, round the corner, to halfway along the part after it (the first
## piece starts at the first point, the last ends at the last). Each piece
## depends only on its corner and the two beside it.
static func line_piece(points: PackedVector2Array, radius: float, k: int) -> PackedVector2Array:
	var n: int = points.size()
	if n == 1:
		return PackedVector2Array([points[0]])
	var start: Vector2 = points[0] if k == 0 else (points[k - 1] + points[k]) * 0.5
	var end: Vector2 = points[n - 1] if k == n - 1 else (points[k] + points[k + 1]) * 0.5
	var piece: PackedVector2Array = PackedVector2Array([start])
	if k > 0 and k < n - 1:
		piece.append_array(_arc(points[k - 1], points[k], points[k + 1], radius))
	piece.append(end)
	return piece


## The rounded corner at c between a and b: points along the arc, or c itself.
static func _arc(a: Vector2, c: Vector2, b: Vector2, radius: float) -> PackedVector2Array:
	var into: float = a.distance_to(c)
	var out: float = c.distance_to(b)
	if radius <= 0.0 or into < 0.01 or out < 0.01:
		return PackedVector2Array([c])
	var u: Vector2 = (c - a) / into
	var v: Vector2 = (b - c) / out
	var turn: float = u.angle_to(v)
	if absf(turn) < 0.02 or absf(turn) > PI - 0.05:
		return PackedVector2Array([c])
	var t: float = minf(radius * tan(absf(turn) * 0.5), minf(into, out) * 0.5)
	var round_radius: float = t / tan(absf(turn) * 0.5)
	var from: Vector2 = c - u * t
	var centre: Vector2 = from + Vector2(-u.y, u.x) * signf(turn) * round_radius
	var start: float = (from - centre).angle()
	var steps: int = maxi(ceili(absf(turn) / deg_to_rad(10.0)), 2)
	var arc: PackedVector2Array = PackedVector2Array()
	for k: int in steps + 1:
		arc.append(centre + Vector2.from_angle(start + turn * k / steps) * round_radius)
	return arc


# --- Ramps placed with a preview (brief 021c) ---------------------------------


func ramp_begin() -> void:
	_snapshot()


## Lays the ramp of a ramp_plan(), in place of the one laid before.
func ramp_to(plan: Dictionary) -> Rect2i:
	if plan.is_empty():
		return _lay_ramp_from(Vector2.ZERO, Vector2.ZERO, 0.0, 0.0)
	return _lay_ramp_from(plan["foot"], plan["top"], plan["low"], plan["high"])


## Where a ramp from `foot` to `top` goes, on the ground as it was before this
## stroke. `mode`: 0 no snapping, 1 turns in 15° steps, 2 in 90° steps. With
## snapping the foot sits on the trench floor and a top near the edge of the
## ground above moves onto it. `moving_foot`: the foot is the end being moved
## (the turn snaps about the top). Returns {"foot", "top", "low", "high",
## "length", "slope" (degrees), "problem" ("" if none)}, or {} if too short.
func ramp_plan(foot: Vector2, top: Vector2, mode: int, moving_foot: bool = false) -> Dictionary:
	var length: float = foot.distance_to(top)
	if length < 0.5:
		return {}
	var way: Vector2 = (top - foot) / length
	if mode != 0:
		var middle: Dictionary = trench_middle(foot, 2.0)
		var reference: float = (middle["way"] as Vector2).angle() if not middle.is_empty() else 0.0
		way = snap_angle(way, reference, 90.0 if mode == 2 else 15.0)
		if moving_foot:
			foot = top - way * length
		else:
			top = foot + way * length
	var low: float = _ref_height(foot)
	var high: float = _ref_height(top)
	if mode != 0:
		low = _lowest_near(foot, 0.5)
		var heights: PackedFloat32Array = PackedFloat32Array()
		var level: float = -INF
		var s: float = 0.0
		while s <= length + EDGE_SNAP:
			heights.append(_ref_height(foot + way * s))
			level = maxf(level, heights[heights.size() - 1])
			s += 0.05
		var edge: int = 0
		while edge < heights.size() and heights[edge] < level - 0.1:
			edge += 1
		if level - low > CUT_MIN and absf(edge * 0.05 - length) <= EDGE_SNAP and edge * 0.05 + Ground.CELL >= 0.5:
			length = edge * 0.05 + Ground.CELL
			top = foot + way * length
			high = level
	var slope: float = rad_to_deg(atan2(absf(high - low), length))
	var problem: String = ""
	var beyond: float = _ref_height(top + way * 0.5) - high
	if slope > TerrainRules.STEEP_SLOPE_DEGREES:
		problem = "Too steep to walk: %d° (the most is %d°)." % [roundi(slope), roundi(TerrainRules.STEEP_SLOPE_DEGREES)]
	elif beyond > WALL_STEP:
		problem = "The top ends against a wall."
	elif beyond < -WALL_STEP:
		problem = "The top ends in mid-air."
	elif _ref_height(foot - way * 0.5) - low < -WALL_STEP:
		problem = "The foot ends in mid-air."
	return {"foot": foot, "top": top, "low": low, "high": high, "length": length, "slope": slope, "problem": problem}


# --- Snapping (brief 021c) ----------------------------------------------------


## `way` turned to the nearest of the steps of `step_degrees` from `reference` (radians).
static func snap_angle(way: Vector2, reference: float, step_degrees: float) -> Vector2:
	var step: float = deg_to_rad(step_degrees)
	return Vector2.from_angle(reference + roundf(angle_difference(reference, way.angle()) / step) * step)


## The end of a line part from `from` towards `to`, snapped: `mode` 0 none,
## 1 15° steps, 2 90° steps (from `reference`, radians); and onto the middle
## line of a trench near `to`, along the snapped way where it meets it.
func snap_end(from: Vector2, to: Vector2, reference: float, mode: int, onto_trenches: bool = true) -> Vector2:
	if mode == 0:
		return to
	var q: Vector2 = to
	var way: Vector2 = Vector2.ZERO
	if from.distance_to(to) > 0.01:
		way = snap_angle((to - from).normalized(), reference, 90.0 if mode == 2 else 15.0)
		q = from + way * maxf((to - from).dot(way), 0.0)
	var middle: Dictionary = trench_middle(to) if onto_trenches else {}
	if middle.is_empty():
		return q
	if way != Vector2.ZERO:
		var crossing: Variant = Geometry2D.line_intersects_line(from, way, middle["at"], middle["way"])
		if crossing != null:
			var hit: Vector2 = crossing
			if hit.distance_to(to) <= SNAP_REACH * 1.5 and (hit - from).dot(way) > 0.0:
				return hit
	return middle["at"]


## The nearest point of the middle line of a trench within `reach` of p, on the
## ground as it was before this stroke: {"at", "way" (along the trench),
## "width"}, or {} if there is none.
func trench_middle(p: Vector2, reach: float = SNAP_REACH) -> Dictionary:
	var h: PackedFloat32Array = _ref_heights()
	var b: PackedFloat32Array = _ref_base()
	var box: Rect2i = _corners_near(p, p, reach + Ground.CELL)
	var best: float = INF
	var c: Vector2 = Vector2.ZERO
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			var n: int = ground.node(ix, iz)
			var away: float = p.distance_to(Vector2(ix, iz) * Ground.CELL)
			if b[n] - h[n] > CUT_MIN and away < best:
				best = away
				c = Vector2(ix, iz) * Ground.CELL
	if best == INF:
		return {}
	# The way along it: the long axis of the cut corners round c.
	var sum: Vector2 = Vector2.ZERO
	var xx: float = 0.0
	var xz: float = 0.0
	var zz: float = 0.0
	var count: int = 0
	var deep: float = 0.0
	box = _corners_near(c, c, 1.75)
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			var n: int = ground.node(ix, iz)
			var q: Vector2 = Vector2(ix, iz) * Ground.CELL
			if b[n] - h[n] > CUT_MIN and q.distance_to(c) <= 1.75:
				sum += q
				xx += q.x * q.x
				xz += q.x * q.y
				zz += q.y * q.y
				count += 1
				deep = maxf(deep, b[n] - h[n])
	var mean: Vector2 = sum / count
	xx = xx / count - mean.x * mean.x
	xz = xz / count - mean.x * mean.y
	zz = zz / count - mean.y * mean.y
	var way: Vector2 = Vector2.from_angle(0.5 * atan2(2.0 * xz, xx - zz))
	# Its edges straight across from c.
	var across: Vector2 = way.orthogonal()
	var sides: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])
	for side: int in 2:
		var s: float = 0.0
		while s < SNAP_MAX_WIDTH and _ref_depth(c + across * (s + 0.05) * (1.0 if side == 0 else -1.0)) >= deep * 0.5:
			s += 0.05
		sides[side] = s + 0.025
	var width: float = sides[0] + sides[1]
	if width > SNAP_MAX_WIDTH:
		return {}
	var mid: Vector2 = c + across * (sides[0] - sides[1]) * 0.5
	var at: Vector2 = mid + way * (p - mid).dot(way)
	if at.distance_to(p) > reach:
		return {}
	return {"at": at, "way": way, "width": width}


## The heights and land the snapping looks at: those before the stroke while
## one is drawn.
func _ref_heights() -> PackedFloat32Array:
	return _before if _active else ground.heights


func _ref_base() -> PackedFloat32Array:
	return _before_base if _active else base


## The height at p between the corners (before this stroke).
func _ref_height(p: Vector2) -> float:
	return _between(_ref_heights(), p)


## How deep the ground is cut at p (before this stroke).
func _ref_depth(p: Vector2) -> float:
	return _between(_ref_base(), p) - _between(_ref_heights(), p)


func _between(values: PackedFloat32Array, p: Vector2) -> float:
	var u: float = clampf(p.x / Ground.CELL, 0.0, ground.cells_x - 0.0001)
	var v: float = clampf(p.y / Ground.CELL, 0.0, ground.cells_z - 0.0001)
	var ix: int = floori(u)
	var iz: int = floori(v)
	u -= ix
	v -= iz
	var n: int = ground.node(ix, iz)
	var top: float = lerpf(values[n], values[n + 1], u)
	var bottom: float = lerpf(values[n + ground.nodes_x], values[n + ground.nodes_x + 1], u)
	return lerpf(top, bottom, v)


## The lowest corner within `far` of p (before this stroke).
func _lowest_near(p: Vector2, far: float) -> float:
	var h: PackedFloat32Array = _ref_heights()
	var box: Rect2i = _corners_near(p, p, far)
	var low: float = _ref_height(p)
	for iz: int in range(box.position.y, box.end.y):
		for ix: int in range(box.position.x, box.end.x):
			if p.distance_to(Vector2(ix, iz) * Ground.CELL) <= far:
				low = minf(low, h[ground.node(ix, iz)])
	return low


# --- Looking --------------------------------------------------------------


## Where a ray from the camera meets the ground, or INF in x if it does not.
func ray_point(origin: Vector3, direction: Vector3) -> Vector3:
	var miss: Vector3 = Vector3(INF, INF, INF)
	if direction.y > -0.001:
		return miss
	var t: float = maxf((Ground.MAX_HEIGHT - origin.y) / direction.y, 0.0)
	var far: float = minf((-Ground.MAX_HEIGHT - origin.y) / direction.y, t + 400.0)
	var table: Rect2 = Rect2(0.0, 0.0, _width(), _depth())
	while t < far:
		var next: float = t + 0.1
		var p: Vector3 = origin + direction * next
		if table.has_point(Vector2(p.x, p.z)) and p.y <= ground.height_at(Vector2(p.x, p.z)):
			for k: int in 8:
				var middle: float = (t + next) / 2.0
				p = origin + direction * middle
				if p.y <= ground.height_at(Vector2(p.x, p.z)):
					next = middle
				else:
					t = middle
			return origin + direction * next
		t = next
	return miss

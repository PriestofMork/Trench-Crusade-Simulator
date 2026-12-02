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
## which gives its Patch for undo. Works without the editor's window.

const STEP: float = Ground.HEIGHT_STEP
enum Brush { NONE, RAISE, LOWER, SMOOTH, FLATTEN, SET, TRENCH, ERASE, MOUND, RAMP, NO_DUCKBOARD, DUCKBOARD }
const BRUSH_NAMES: Array[String] = ["Off", "Raise", "Lower", "Smooth", "Flatten", "Set height", "Trench", "Erase trench or ramp", "Mound", "Ramp", "Remove duckboards", "Add duckboards"]
## Raise and lower at full strength, inches a second.
const RAISE_SPEED: float = 4.0
## How fast the other land brushes work at full strength, shares a second.
const BLEND_SPEED: float = 8.0
const BANK_SLOPE: float = 45.0


## What one stroke changed: a rectangle of corners before and after.
class Patch:
	extends RefCounted
	var corners: Rect2i
	var cells: Rect2i
	var heights: Array[PackedFloat32Array] = []
	var base: Array[PackedFloat32Array] = []
	var marks: Array[PackedByteArray] = []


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

var ground: Ground
var base: PackedFloat32Array

var _before: PackedFloat32Array
var _before_base: PackedFloat32Array
var _before_marks: PackedByteArray
var _touched: Rect2i = Rect2i()
var _last: Vector2
var _start: Vector2
var _level: float = 0.0


func _init(width: float, depth: float, heights: PackedFloat32Array = PackedFloat32Array(), marks: PackedByteArray = PackedByteArray(), p_base: PackedFloat32Array = PackedFloat32Array()) -> void:
	ground = Ground.new(width, depth, heights, marks)
	base = p_base.duplicate() if p_base.size() == ground.heights.size() else ground.heights.duplicate()


## Nothing shaped and nothing marked: the map needs no ground.
func is_blank() -> bool:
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
	return data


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
	return _fitted(w, d, sheet["heights"], sheet["marks"], land, width, depth)


## This sheet cut or grown to another table size.
func fitted(width: float, depth: float) -> GroundSheet:
	return _fitted(_width(), _depth(), ground.heights, ground.marks, base, width, depth)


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
	return radius


func begin(at: Vector2) -> Rect2i:
	_before = ground.heights.duplicate()
	_before_base = base.duplicate()
	_before_marks = ground.marks.duplicate()
	_touched = Rect2i()
	_start = at
	_last = at
	_level = ground.height_at(at)
	return drag_to(at)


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
		Brush.TRENCH:
			return _dig(from, at)
		Brush.ERASE:
			return _erase(from, at)
		Brush.MOUND:
			return _heap(from, at)
		Brush.RAMP:
			return _lay_ramp(at)
		Brush.NO_DUCKBOARD, Brush.DUCKBOARD:
			return _set_duckboards(from, at)
	return Rect2i()


## Ends the stroke: its Patch, or null if nothing changed.
func end() -> Patch:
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
	if patch.heights[0] == patch.heights[1] and patch.base[0] == patch.base[1] and patch.marks[0] == patch.marks[1]:
		return null
	return patch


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
	return _changed(box)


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
	return _changed(box)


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
	return _changed(box)


## The ramp from where the stroke began to `at`, laid anew each time.
func _lay_ramp(at: Vector2) -> Rect2i:
	var old: Rect2i = _touched
	for iz: int in range(old.position.y, old.end.y):
		for ix: int in range(old.position.x, old.end.x):
			var n: int = ground.node(ix, iz)
			ground.heights[n] = _before[n]
	ground.marks = _before_marks.duplicate()
	var half: float = trench_width / 2.0
	var length: float = _start.distance_to(at)
	var box: Rect2i = old
	if length >= 0.5:
		var along: Vector2 = (at - _start) / length
		var high: float = _height_before(at)
		box = _corners_near(_start, at, half + Ground.CELL)
		for iz: int in range(box.position.y, box.end.y):
			for ix: int in range(box.position.x, box.end.x):
				var d: Vector2 = Vector2(ix, iz) * Ground.CELL - _start
				var t: float = d.dot(along)
				if absf(d.cross(along)) > half or t < -Ground.CELL * 0.75 or t > length + Ground.CELL * 0.75:
					continue
				var n: int = ground.node(ix, iz)
				ground.heights[n] = lerpf(_level, high, clampf(t / length, 0.0, 1.0))
				for dz: int in [-1, 0]:
					for dx: int in [-1, 0]:
						var x: int = ix + dx
						var z: int = iz + dz
						if x >= 0 and z >= 0 and x < ground.cells_x and z < ground.cells_z:
							ground.marks[z * ground.cells_x + x] |= Ground.RAMP
		if old.has_area():
			box = box.merge(old)
	return _changed(box)


## Takes the planks off the trench cells in reach, or puts them back.
func _set_duckboards(a: Vector2, b: Vector2) -> Rect2i:
	var box: Rect2i = _corners_near(a, b, reach())
	for iz: int in range(box.position.y, mini(box.end.y, ground.cells_z)):
		for ix: int in range(box.position.x, mini(box.end.x, ground.cells_x)):
			var cell: int = iz * ground.cells_x + ix
			if ground.marks[cell] == 0 or _distance(Vector2(ix + 0.5, iz + 0.5) * Ground.CELL, a, b) > reach():
				continue
			if brush == Brush.NO_DUCKBOARD:
				ground.marks[cell] |= Ground.NO_DUCKBOARD
			else:
				ground.marks[cell] &= ~Ground.NO_DUCKBOARD
	return _changed(box)


## The ground's height at p when the stroke began, at the nearest corner.
func _height_before(p: Vector2) -> float:
	var ix: int = clampi(roundi(p.x / Ground.CELL), 0, ground.cells_x)
	var iz: int = clampi(roundi(p.y / Ground.CELL), 0, ground.cells_z)
	return _before[ground.node(ix, iz)]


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

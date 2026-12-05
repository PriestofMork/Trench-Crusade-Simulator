class_name TrenchLayout
extends RefCounted
## Where the drawn parts of the trenches go (brief 021b): the wall runs along
## the outline, the duckboards down the middle and the planks on ramps. Plain
## data, worked out from the ground and the map's seed alone, so every player
## and every load gets the same. Drawing only: the rules use the outline itself.
##
## Wide floors (craters, pits) get a deck of duckboard panels instead of the
## middle line, and hand-placed duckboard runs (brief 021c) are laid where
## they were drawn; the automatic boards make room for them.
##
## The table is split into squares (GroundMesh.CHUNK cells). A run never goes
## past its square and only looks at the squares next to it, so after a brush
## stroke only the squares near it need to be worked out again.

## The drawn wall line stays within this of the rules' edge, inches.
const MAX_SHIFT: float = 0.15
const STRAIGHTEN: float = 0.055
const MIN_PART: float = 0.45
## Lower walls than this are drawn as mud.
const MIN_BOARD_HEIGHT: float = 0.7
const CHUNK_SIZE: float = GroundMesh.CHUNK * Ground.CELL
## How far back the ground is cut away behind the edge, where the wall covers it.
const BOARD_CUT: float = 0.55
const MUD_CUT: float = 0.33
const PLANK_STEP: float = 0.333
const PLANK_GAP: float = 0.04
## The planks end this far short of the walls, both sides together.
const PLANK_SHORT: float = 0.27
## Hand-placed runs: how long their planks are, inches.
const RUN_WIDTH: float = 2.2
## Floors wider than this get a deck, inches.
const DECK_WIDTH: float = 4.0
## A deck's boards keep this far from the walls.
const DECK_GAP: float = 0.4
## A deck panel: this many planks, each this long (a run's in a 2.7" trench).
const PANEL_PLANKS: int = 6
const PANEL_WIDTH: float = 2.4
## The space between panels.
const PANEL_SPACE: float = 0.12
## How far round the squares asked for the deck shapes are worked out, cells.
const DECK_MARGIN: int = 20

## What a run's end meets: nothing, a ramp, or another run.
enum Join { OPEN, RAMP, BOARD, MUD }


## One stretch of wall of one style inside one square.
class Run:
	extends RefCounted
	var board: bool
	var square: Vector2i
	## The wall line. The trench is on the side of (-d.y, d.x).
	var points: PackedVector2Array = PackedVector2Array()
	## Per point, the way into the trench, made longer at corners.
	var out: PackedVector2Array = PackedVector2Array()
	## Per point, how the line turns there (below 0: the high ground juts out).
	var turns: PackedFloat32Array = PackedFloat32Array()
	## Per point, how far back the wall may go before parts would cross.
	var back: PackedFloat32Array = PackedFloat32Array()
	var floors: PackedFloat32Array = PackedFloat32Array()
	var tops: PackedFloat32Array = PackedFloat32Array()
	var starts: Join = Join.OPEN
	var ends: Join = Join.OPEN

	func part_direction(i: int) -> Vector2:
		return (points[i + 1] - points[i]).normalized()

	func height(i: int) -> float:
		return tops[i] - floors[i]


## One plank: its middle, the way it runs (unit), up, length and width.
class Plank:
	extends RefCounted
	var at: Vector3
	var along: Vector3
	var up: Vector3
	var length: float
	var width: float
	var square: Vector2i


var ground: Ground
var seed_number: int
var runs: Array[Run] = []
var planks: Array[Plank] = []
## The outline parts, for cutting the ground: [a, b, height halfway up at a, the
## same at b, cut, open a, open b].
var _edges: Array[Array] = []
## past_cut() of the points asked for so far.
var _past: Dictionary[Vector2, float] = {}
## The edges near each square inch.
var _edge_bins: Dictionary[Vector2i, PackedInt32Array] = {}
## The cells under a deck.
var _deck: Dictionary[Vector2i, bool] = {}


## The layout of the squares in `squares` (all by default).
## `runs`: the hand-placed duckboard runs, laid with or without `duckboards`.
static func make(p_ground: Ground, p_seed: int, duckboards: bool = true, squares: Rect2i = Rect2i(0, 0, 10000, 10000), runs: Array[PackedVector2Array] = []) -> TrenchLayout:
	var layout: TrenchLayout = TrenchLayout.new()
	layout.ground = p_ground
	layout.seed_number = p_seed
	var all: Rect2i = Rect2i(0, 0, GroundMesh.chunks_x(p_ground), GroundMesh.chunks_z(p_ground))
	squares = squares.intersection(all)
	var near: Rect2i = squares.grow(1).intersection(all)
	var cells: Rect2i = Rect2i(near.position * GroundMesh.CHUNK, near.size * GroundMesh.CHUNK)
	cells = cells.intersection(Rect2i(0, 0, p_ground.cells_x, p_ground.cells_z))
	for chain: Dictionary in p_ground.trench_outlines(true, cells):
		layout._add_chain(chain)
	if duckboards:
		layout._add_duckboards(cells)
		layout._add_ramp_planks(cells)
	layout._add_hand_runs(runs)
	return layout


## A number from 0 to 1 that depends only on the seed, the place and `salt`.
func chance(p: Vector2, salt: int) -> float:
	var v: int = hash(Vector4i(seed_number, roundi(p.x * 100.0), roundi(p.y * 100.0), salt))
	return float(v & 0xFFFFFF) / 0x1000000


static func square_of(p: Vector2) -> Vector2i:
	return Vector2i((p / CHUNK_SIZE).floor())


# --- Walls -----------------------------------------------------------------


func _add_chain(chain: Dictionary) -> void:
	var points: PackedVector2Array = chain["points"]
	var tops: PackedFloat32Array = chain["tops"]
	var floors: PackedFloat32Array = chain["floors"]
	var marks: PackedByteArray = chain["marks"]
	var closed: bool = chain["closed"]
	var parts: int = marks.size()
	var count: int = points.size()
	# What each part is: 0 mud, 1 board, 2 beside a ramp; and its square.
	var kinds: PackedByteArray = PackedByteArray()
	var homes: Array[Vector2i] = []
	for k: int in parts:
		var l: int = (k + 1) % count
		var high: float = maxf(tops[k] - floors[k], tops[l] - floors[l])
		var kind: int = 0
		if marks[k] & Ground.RAMP != 0:
			kind = 2
		elif marks[k] & Ground.STYLE_MASK == Ground.Style.BOARD and high >= MIN_BOARD_HEIGHT:
			kind = 1
		kinds.append(kind)
		homes.append(square_of((points[k] + points[l]) * 0.5))
		var halfway: Vector2 = Vector2(tops[k] + floors[k], tops[l] + floors[l]) * 0.5
		# Towards an open end the ground is cut back less and less.
		var ending: float = INF if closed else minf(points[k].distance_to(points[0]), points[l].distance_to(points[count - 1]))
		high *= clampf(ending / 1.2, 0.0, 1.0)
		if marks[k] & Ground.STYLE_MASK == Ground.Style.BANK:
			high = 0.0
		_add_edge(points[k], points[l], halfway, kind == 1, high, not closed and k == 0, not closed and k == parts - 1)
	var breaks: PackedInt32Array = PackedInt32Array()
	for k: int in parts:
		if k == 0 and not closed:
			breaks.append(0)
			continue
		var before: int = (k + parts - 1) % parts
		if kinds[k] != kinds[before] or homes[k] != homes[before]:
			breaks.append(k)
	if breaks.is_empty():
		# A ring inside one square starts at its first point.
		var first: int = 0
		for k: int in count:
			if points[k] < points[first]:
				first = k
		breaks.append(first)
	var made: Array[Run] = []
	var run_kinds: PackedByteArray = PackedByteArray()
	for b: int in breaks.size():
		var from: int = breaks[b]
		var to: int = breaks[b + 1] if b + 1 < breaks.size() else (breaks[0] + parts if closed else parts)
		made.append(_run(points, tops, floors, from, to, kinds[from % parts] == 1, homes[from % parts]))
		run_kinds.append(kinds[from % parts])
	for k: int in made.size():
		var before: int = k - 1 if k > 0 else (made.size() - 1 if closed else -1)
		var after: int = k + 1 if k + 1 < made.size() else (0 if closed else -1)
		made[k].starts = _join(run_kinds, before)
		made[k].ends = _join(run_kinds, after)
		_finish(made[k], made[before] if before >= 0 else null, made[after] if after >= 0 else null)
		runs.append(made[k])


static func _join(kinds: PackedByteArray, k: int) -> Join:
	if k < 0:
		return Join.OPEN
	return [Join.MUD, Join.BOARD, Join.RAMP][kinds[k]] as Join


## The run over the outline's points `from` to `to` (counted on past the end
## for a ring): straightened, with a few small kinks.
func _run(points: PackedVector2Array, tops: PackedFloat32Array, floors: PackedFloat32Array, from: int, to: int, board: bool, square: Vector2i) -> Run:
	var count: int = points.size()
	var line: PackedVector2Array = PackedVector2Array()
	var line_tops: PackedFloat32Array = PackedFloat32Array()
	var line_floors: PackedFloat32Array = PackedFloat32Array()
	for k: int in range(from, to + 1):
		line.append(points[k % count])
		line_tops.append(tops[k % count])
		line_floors.append(floors[k % count])
	var keep: PackedInt32Array = PackedInt32Array([0])
	keep = _straighten(line, 0, line.size() - 1, keep)
	keep.append(line.size() - 1)
	# No parts too short for a board bay, where the line allows it.
	var k: int = 1
	while k < keep.size() - 1:
		var short: bool = line[keep[k]].distance_to(line[keep[k - 1]]) < MIN_PART or line[keep[k]].distance_to(line[keep[k + 1]]) < MIN_PART
		if short and keep.size() > 4 and _off_line(line, keep[k - 1], keep[k + 1]).x < 0.085:
			keep.remove_at(k)
		else:
			k += 1
	var run: Run = Run.new()
	run.board = board
	run.square = square
	for j: int in keep.size():
		var i: int = keep[j]
		run.points.append(line[i])
		run.tops.append(line_tops[i])
		run.floors.append(line_floors[i])
		if j + 1 < keep.size():
			var n: int = keep[j + 1]
			_add_kinks(run, line[i], line[n], Vector2(line_tops[i], line_tops[n]), Vector2(line_floors[i], line_floors[n]))
	return run


## The point between a and b furthest from the straight line: (how far, which).
static func _off_line(line: PackedVector2Array, a: int, b: int) -> Vector2:
	var worst: Vector2 = Vector2(0.0, a)
	for k: int in range(a + 1, b):
		var away: float = line[k].distance_to(Geometry2D.get_closest_point_to_segment(line[k], line[a], line[b]))
		if away > worst.x:
			worst = Vector2(away, k)
	return worst


## `keep` with the points between a and b that the line cannot do without.
static func _straighten(line: PackedVector2Array, a: int, b: int, keep: PackedInt32Array) -> PackedInt32Array:
	var worst: Vector2 = _off_line(line, a, b)
	if b - a < 2 or worst.x < STRAIGHTEN:
		return keep
	var middle: int = int(worst.y)
	keep = _straighten(line, a, middle, keep)
	keep.append(middle)
	return _straighten(line, middle, b, keep)


## One to three small kinks in a long straight part, mostly away from the trench.
func _add_kinks(run: Run, a: Vector2, b: Vector2, tops: Vector2, floors: Vector2) -> void:
	var length: float = a.distance_to(b)
	if length < 1.4:
		return
	var d: Vector2 = (b - a) / length
	var into: Vector2 = Vector2(-d.y, d.x)
	var count: int = maxi(mini(1 + int(chance(a, 1) * 3.0), int(length / 1.1) - 1), 1)
	for k: int in count:
		var t: float = (k + 1.0 + (chance(a, 10 + k) - 0.5) * 0.4) / (count + 1.0)
		var off: float = -lerpf(0.035, 0.085, chance(a, 20 + k)) if chance(a, 30 + k) < 0.8 else lerpf(0.02, 0.05, chance(a, 20 + k))
		run.points.append(a.lerp(b, t) + into * off)
		run.tops.append(lerpf(tops.x, tops.y, t))
		run.floors.append(lerpf(floors.x, floors.y, t))


## Corners, and how high the ground behind the wall is.
func _finish(run: Run, before: Run, after: Run) -> void:
	var count: int = run.points.size()
	for k: int in count:
		var d0: Vector2 = Vector2.ZERO
		var d1: Vector2 = Vector2.ZERO
		if k > 0:
			d0 = run.part_direction(k - 1)
		elif before != null:
			d0 = before.part_direction(before.points.size() - 2)
		if k < count - 1:
			d1 = run.part_direction(k)
		elif after != null:
			d1 = after.part_direction(0)
		if d0 == Vector2.ZERO:
			d0 = d1
		if d1 == Vector2.ZERO:
			d1 = d0
		var turn: float = d0.angle_to(d1)
		var middle: Vector2 = (d0 + d1).normalized() if d0.dot(d1) > -0.99 else d0
		run.turns.append(turn)
		run.out.append(Vector2(-middle.y, middle.x) / maxf(cos(turn * 0.5), 0.6))
		var limit: float = 10.0
		if turn < -0.01:
			var shortest: float = INF
			if k > 0:
				shortest = minf(shortest, run.points[k].distance_to(run.points[k - 1]))
			if k < count - 1:
				shortest = minf(shortest, run.points[k].distance_to(run.points[k + 1]))
			limit = 0.47 * shortest / tan(minf(-turn, 2.8) * 0.5)
		run.back.append(limit)
		if run.board:
			var behind: float = ground.height_at(run.points[k] - run.out[k] * minf(0.5, limit))
			if absf(behind - run.tops[k]) < 0.35:
				run.tops[k] = behind


# --- The ground's edge -------------------------------------------------------


func _add_edge(a: Vector2, b: Vector2, halfway: Vector2, board: bool, high: float, open_a: bool, open_b: bool) -> void:
	_edges.append([a, b, halfway.x, halfway.y, (BOARD_CUT if board else MUD_CUT) * clampf(high, 0.0, 1.0), open_a, open_b])
	var low: Vector2i = Vector2i((a.min(b) - Vector2(0.9, 0.9)).floor())
	var far: Vector2i = Vector2i((a.max(b) + Vector2(0.9, 0.9)).floor())
	for z: int in range(low.y, far.y + 1):
		for x: int in range(low.x, far.x + 1):
			var key: Vector2i = Vector2i(x, z)
			var bin: PackedInt32Array = _edge_bins.get(key, PackedInt32Array())
			bin.append(_edges.size() - 1)
			_edge_bins[key] = bin


## Whether some trench edge is near p.
func is_near(p: Vector2) -> bool:
	return _edge_bins.has(Vector2i(p.floor()))


## Whether a point of the ground is behind a trench edge (on its high side).
func is_behind(at: Vector3) -> bool:
	var p: Vector2 = Vector2(at.x, at.z)
	var best: float = INF
	var result: bool = false
	for i: int in _edge_bins.get(Vector2i(p.floor()), PackedInt32Array()):
		var edge: Array = _edges[i]
		var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, edge[0], edge[1])
		var away: float = p.distance_squared_to(q)
		if away < best:
			best = away
			var a: Vector2 = edge[0]
			var b: Vector2 = edge[1]
			var t: float = q.distance_to(a) / maxf(a.distance_to(b), 0.0001)
			result = at.y > lerpf(edge[2], edge[3], t) and not (edge[5] and t < 0.001) and not (edge[6] and t > 0.999)
	return result


## How far p is past the cut behind the trench edges; below 0 where ground
## behind an edge is not drawn.
func past_cut(p: Vector2) -> float:
	if _past.has(p):
		return _past[p]
	var result: float = 1.0
	for i: int in _edge_bins.get(Vector2i(p.floor()), PackedInt32Array()):
		var edge: Array = _edges[i]
		result = minf(result, p.distance_to(Geometry2D.get_closest_point_to_segment(p, edge[0], edge[1])) - float(edge[4]))
	_past[p] = result
	return result


# --- Duckboards --------------------------------------------------------------


## The distance from p to the nearest trench edge, up to about 4".
func _clearance(p: Vector2) -> float:
	var best: float = 100.0
	var middle: Vector2i = Vector2i(p.floor())
	for ring: int in 5:
		for z: int in range(middle.y - ring, middle.y + ring + 1):
			for x: int in range(middle.x - ring, middle.x + ring + 1):
				if maxi(absi(x - middle.x), absi(z - middle.y)) != ring:
					continue
				for i: int in _edge_bins.get(Vector2i(x, z), PackedInt32Array()):
					var edge: Array = _edges[i]
					best = minf(best, p.distance_to(Geometry2D.get_closest_point_to_segment(p, edge[0], edge[1])))
		if best < ring + 0.5:
			break
	return best


## Whether a cell is trench floor.
func _is_floor(ix: int, iz: int) -> bool:
	if ix < 0 or iz < 0 or ix >= ground.cells_x or iz >= ground.cells_z:
		return false
	var mark: int = ground.marks[iz * ground.cells_x + ix]
	if mark & Ground.STYLE_MASK == 0 or mark & Ground.RAMP != 0 or ground.has_wall(ix, iz):
		return false
	var n: int = iz * ground.nodes_x + ix
	var a: float = ground.heights[n]
	if maxf(absf(ground.heights[n + 1] - a), absf(ground.heights[n + ground.nodes_x] - a)) >= 0.07:
		return false
	if mark & Ground.STYLE_MASK == Ground.Style.BANK:
		# Level ground above the bank is not its floor.
		for step: Vector2i in _RING:
			var x: int = clampi(ix + step.x * 2, 0, ground.cells_x)
			var z: int = clampi(iz + step.y * 2, 0, ground.cells_z)
			if ground.corner_height(x, z) < a - 0.12:
				return false
	return true


func _add_duckboards(cells: Rect2i) -> void:
	_add_decks(cells)
	# The rest of the floor, thinned to a line down its middle.
	var on: Dictionary[Vector2i, bool] = {}
	for iz: int in range(cells.position.y, cells.end.y):
		for ix: int in range(cells.position.x, cells.end.x):
			if ground.marks[iz * ground.cells_x + ix] != 0 and not _deck.has(Vector2i(ix, iz)) and _is_floor(ix, iz):
				on[Vector2i(ix, iz)] = true
	if on.is_empty():
		return
	_thin(on)
	for path: Array in _paths(on):
		_lay_path(path)


const _RING: Array[Vector2i] = [
	Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1),
]


## Thins a shape to a line one cell wide (Zhang and Suen's way).
static func _thin(on: Dictionary[Vector2i, bool]) -> void:
	var look: Array[Vector2i] = []
	look.assign(on.keys())
	while true:
		var gone: int = 0
		for pass_number: int in 2:
			var drop: Array[Vector2i] = []
			for cell: Vector2i in look:
				if not on.has(cell):
					continue
				var ring: int = 0
				for k: int in 8:
					if on.has(cell + _RING[k]):
						ring |= 1 << k
				if ring == 255:
					continue
				var count: int = 0
				var starts: int = 0
				for k: int in 8:
					if ring & (1 << k):
						count += 1
					elif ring & (1 << ((k + 1) % 8)):
						starts += 1
				if count < 2 or count > 6 or starts != 1:
					continue
				# Bits: 0 north, 2 east, 4 south, 6 west.
				if pass_number == 0:
					if ring & 21 == 21 or ring & 84 == 84:
						continue
				elif ring & 69 == 69 or ring & 81 == 81:
					continue
				drop.append(cell)
			for cell: Vector2i in drop:
				on.erase(cell)
			gone += drop.size()
		if gone == 0:
			return
		look.assign(on.keys())


## The thinned line as paths between its ends and crossings, without spurs:
## [cells, start is free, end is free, start is a crossing, end is a crossing].
func _paths(on: Dictionary[Vector2i, bool]) -> Array[Array]:
	var links: Dictionary[Vector2i, Array] = {}
	for cell: Vector2i in on:
		var next: Array = []
		for k: int in [0, 2, 4, 6]:
			if on.has(cell + _RING[k]):
				next.append(cell + _RING[k])
		for k: int in [1, 3, 5, 7]:
			# A corner step only where no straight way leads there.
			if on.has(cell + _RING[k]) and not on.has(cell + _RING[k - 1]) and not on.has(cell + _RING[(k + 1) % 8]):
				next.append(cell + _RING[k])
		links[cell] = next
	for _round: int in 3:
		if not _cut_spurs(links):
			break
	var result: Array[Array] = []
	var used: Dictionary[Vector4i, bool] = {}
	for closed: int in 2:
		for cell: Vector2i in links:
			if closed == 0 and links[cell].size() == 2:
				continue
			for next: Vector2i in links[cell]:
				if used.has(Vector4i(cell.x, cell.y, next.x, next.y)):
					continue
				var path: Array[Vector2i] = [cell]
				var before: Vector2i = cell
				var at: Vector2i = next
				while true:
					path.append(at)
					used[Vector4i(before.x, before.y, at.x, at.y)] = true
					used[Vector4i(at.x, at.y, before.x, before.y)] = true
					if links[at].size() != 2 or at == cell:
						break
					var onward: Vector2i = links[at][0] if links[at][0] != before else links[at][1]
					before = at
					at = onward
				var last: int = links[at].size()
				result.append([path, links[cell].size() == 1, last == 1, links[cell].size() > 2, last > 2])
	_choose_through(result)
	return result


## Where three or more paths meet, the two that run on straightest keep their
## planks up to the middle: their "is a crossing" is taken back.
static func _choose_through(paths: Array[Array]) -> void:
	var meets: Dictionary[Vector2i, Array] = {}
	for path: Array in paths:
		var cells: Array[Vector2i] = path[0]
		for which: int in 2:
			if not path[3 + which]:
				continue
			var at: Vector2i = cells[0] if which == 0 else cells[cells.size() - 1]
			var to: Vector2i = cells[mini(8, cells.size() - 1)] if which == 0 else cells[maxi(cells.size() - 9, 0)]
			if not meets.has(at):
				meets[at] = []
			meets[at].append([path, which, Vector2(to - at).normalized()])
	for at: Vector2i in meets:
		var here: Array = meets[at]
		var best: float = INF
		var pair: Array = []
		for j: int in here.size():
			for k: int in range(j + 1, here.size()):
				var bend: float = (here[j][2] as Vector2).dot(here[k][2])
				if bend < best:
					best = bend
					pair = [here[j], here[k]]
		for one: Array in pair:
			one[0][3 + int(one[1])] = false


## Takes off side branches no longer than the trench is wide.
func _cut_spurs(links: Dictionary[Vector2i, Array]) -> bool:
	var any: bool = false
	var ends: Array[Vector2i] = []
	for cell: Vector2i in links:
		if links[cell].size() == 1:
			ends.append(cell)
	for end: Vector2i in ends:
		var path: Array[Vector2i] = [end]
		var at: Vector2i = end
		while links[at].size() <= 2 and path.size() < 40:
			var found: bool = false
			for next: Vector2i in links[at]:
				if not path.has(next):
					at = next
					found = true
					break
			if not found:
				break
			path.append(at)
		if links[at].size() <= 2:
			continue
		if path.size() * Ground.CELL > _clearance((Vector2(at) + Vector2(0.5, 0.5)) * Ground.CELL) * 1.25 + 0.5:
			continue
		path.pop_back()
		links[at].erase(path[path.size() - 1])
		for cell: Vector2i in path:
			links.erase(cell)
		any = true
	return any


## Planks along one path.
func _lay_path(entry: Array) -> void:
	var cells: Array[Vector2i] = entry[0]
	var line: PackedVector2Array = PackedVector2Array()
	for cell: Vector2i in cells:
		line.append((Vector2(cell) + Vector2(0.5, 0.5)) * Ground.CELL)
	for _round: int in 10:
		var smooth: PackedVector2Array = line.duplicate()
		for k: int in range(1, line.size() - 1):
			smooth[k] = (line[k - 1] + line[k] * 2.0 + line[k + 1]) * 0.25
		line = smooth
	# A free end runs on to just before the wall.
	for which: int in 2:
		if line.size() < 2 or not entry[1 + which]:
			continue
		var end: Vector2 = line[0] if which == 0 else line[line.size() - 1]
		var from: Vector2 = line[mini(6, line.size() - 1)] if which == 0 else line[maxi(line.size() - 7, 0)]
		var way: Vector2 = (end - from).normalized()
		var at: Vector2 = end
		while at.distance_to(end) < 3.0 and _clearance(at + way * 0.1) > 0.22 and _on_boards(at + way * 0.1):
			at += way * 0.1
		if at != end:
			if which == 0:
				line.insert(0, at)
			else:
				line.append(at)
	var total: float = 0.0
	for k: int in line.size() - 1:
		total += line[k].distance_to(line[k + 1])
	var from_s: float = _clearance(line[0]) * 0.85 if entry[3] else 0.0
	var to_s: float = total - (_clearance(line[line.size() - 1]) * 0.85 if entry[4] else 0.0)
	# The planks of one square are spaced out on their own.
	var s: float = 0.0
	var pieces: Array[Vector2] = []
	var home: Vector2i = square_of(line[0])
	var began: float = 0.0
	for k: int in line.size() - 1:
		s += line[k].distance_to(line[k + 1])
		var now: Vector2i = square_of(line[k + 1])
		if now != home or k == line.size() - 2:
			pieces.append(Vector2(maxf(began, from_s), minf(s, to_s)))
			home = now
			began = s
	for piece: Vector2 in pieces:
		_lay_piece(line, total, piece)


func _lay_piece(line: PackedVector2Array, total: float, piece: Vector2) -> void:
	var length: float = piece.y - piece.x
	if length < PLANK_STEP * 0.6:
		return
	var count: int = maxi(roundi(length / PLANK_STEP), 1)
	var mud: int = 0
	var points: PackedVector2Array = PackedVector2Array()
	var ways: PackedVector2Array = PackedVector2Array()
	var widths: PackedFloat32Array = PackedFloat32Array()
	for k: int in count:
		var s: float = piece.x + (k + 0.5) * length / count
		points.append(_at(line, s))
		ways.append((_at(line, minf(s + 0.35, total)) - _at(line, maxf(s - 0.35, 0.0))).normalized())
		widths.append(_clearance(points[k]) * 2.0)
		if _style(points[k]) != Ground.Style.BOARD:
			mud += 1
	if mud * 2 > count:
		_lay_long(line, piece)
		return
	for k: int in count:
		var width: float = widths[k]
		for j: int in range(maxi(k - 3, 0), mini(k + 4, count)):
			width = minf(width, maxf(widths[j], 1.6))
		var long: float = minf(minf(width, widths[k] + 0.3), 5.0) - PLANK_SHORT
		if long > 0.3 and _on_boards(points[k]):
			_add_plank(points[k], ways[k].orthogonal(), long, length / count - PLANK_GAP, 1.0)


## Two or three long planks along the middle (mud and bank trenches).
func _lay_long(line: PackedVector2Array, piece: Vector2) -> void:
	var s: float = piece.x
	while s < piece.y - 0.4:
		var at: Vector2 = _at(line, s)
		var long: float = minf(lerpf(1.6, 2.4, chance(at, 41)), piece.y - s)
		var middle: Vector2 = _at(line, s + long * 0.5)
		var way: Vector2 = (_at(line, s + long) - at).normalized()
		var count: int = 3 if chance(at, 42) < 0.6 else 2
		for k: int in count:
			var p: Vector2 = middle + way.orthogonal() * (k - (count - 1) * 0.5) * 0.32
			if _on_boards(p) and _clearance(p) > 0.3:
				_add_plank(p, way.rotated(deg_to_rad((chance(p, 43) - 0.5) * 4.0)), long - 0.03, 0.26, 3.0)
		s += long


func _add_plank(p: Vector2, way: Vector2, length: float, width: float, roll_degrees: float) -> void:
	var plank: Plank = Plank.new()
	plank.at = Vector3(p.x, ground.height_at(p) + chance(p, 50) * 0.008, p.y)
	var roll: float = deg_to_rad((chance(p, 51) - 0.5) * roll_degrees)
	var pitch: float = deg_to_rad((chance(p, 52) - 0.5) * 0.4)
	plank.along = Vector3(way.x, sin(pitch), way.y).normalized()
	plank.up = Vector3(-way.y * sin(roll), 1.0, way.x * sin(roll)).normalized()
	plank.length = length
	plank.width = width
	plank.square = square_of(p)
	planks.append(plank)


func _style(p: Vector2) -> int:
	var cell: Vector2i = Vector2i((p / Ground.CELL).floor())
	if cell.x < 0 or cell.y < 0 or cell.x >= ground.cells_x or cell.y >= ground.cells_z:
		return 0
	return ground.marks[cell.y * ground.cells_x + cell.x] & Ground.STYLE_MASK


func _on_boards(p: Vector2) -> bool:
	var cell: Vector2i = Vector2i((p / Ground.CELL).floor())
	return not _deck.has(cell) and _is_floor(cell.x, cell.y) and ground.marks[cell.y * ground.cells_x + cell.x] & Ground.NO_DUCKBOARD == 0


static func _at(line: PackedVector2Array, s: float) -> Vector2:
	for k: int in line.size() - 1:
		var l: float = line[k].distance_to(line[k + 1])
		if s <= l:
			return line[k].lerp(line[k + 1], s / l if l > 0.0 else 0.0)
		s -= l
	return line[line.size() - 1]


# --- Decks (brief 021c) --------------------------------------------------------


## Where the floor is wider than DECK_WIDTH: duckboard panels side by side,
## turned to the hole's longest way, DECK_GAP short of the walls.
func _add_decks(cells: Rect2i) -> void:
	var area: Rect2i = cells.grow(DECK_MARGIN).intersection(Rect2i(0, 0, ground.cells_x, ground.cells_z))
	var w: int = area.size.x
	var h: int = area.size.y
	# How far each floor cell is from the nearest cell that is not floor, cells
	# (a chamfer distance; past the area counts as not floor).
	var far: PackedFloat32Array = PackedFloat32Array()
	far.resize(w * h)
	var any: bool = false
	for z: int in h:
		for x: int in w:
			var ix: int = area.position.x + x
			var iz: int = area.position.y + z
			if ground.marks[iz * ground.cells_x + ix] & Ground.STYLE_MASK != 0 and _is_floor(ix, iz):
				far[z * w + x] = 1000.0
				any = true
	if not any:
		return
	for back: int in 2:
		var dz: int = -1 if back == 0 else 1
		var z_range: Array = range(h) if back == 0 else range(h - 1, -1, -1)
		var x_range: Array = range(w) if back == 0 else range(w - 1, -1, -1)
		for z: int in z_range:
			for x: int in x_range:
				var i: int = z * w + x
				if far[i] == 0.0:
					continue
				var best: float = far[i]
				for step: Vector3 in [Vector3(dz, 0, 1.0), Vector3(-1, dz, 1.414), Vector3(0, dz, 1.0), Vector3(1, dz, 1.414)]:
					var x2: int = x + int(step.x)
					var z2: int = z + int(step.y)
					var there: float = far[z2 * w + x2] if x2 >= 0 and z2 >= 0 and x2 < w and z2 < h else 0.0
					best = minf(best, there + step.z)
				far[i] = best
	# The middles of the wide places, grown back out by half the width.
	var core: float = (DECK_WIDTH * 0.5 + Ground.CELL * 0.5) / Ground.CELL
	var reach: int = roundi(DECK_WIDTH * 0.5 / Ground.CELL)
	var deck: Dictionary[Vector2i, bool] = {}
	for z: int in h:
		for x: int in w:
			if far[z * w + x] < core:
				continue
			var edge: bool = false
			for k: int in [0, 2, 4, 6]:
				var x2: int = x + _RING[k].x
				var z2: int = z + _RING[k].y
				if x2 < 0 or z2 < 0 or x2 >= w or z2 >= h or far[z2 * w + x2] < core:
					edge = true
			if not edge:
				deck[Vector2i(x, z)] = true
				continue
			for oz: int in range(-reach, reach + 1):
				for ox: int in range(-reach, reach + 1):
					var x2: int = x + ox
					var z2: int = z + oz
					if ox * ox + oz * oz <= reach * reach and x2 >= 0 and z2 >= 0 and x2 < w and z2 < h and far[z2 * w + x2] > 0.0:
						deck[Vector2i(x2, z2)] = true
	if deck.is_empty():
		return
	# The floor left round a deck is too thin for a run of its own.
	for cell: Vector2i in deck.keys():
		for oz: int in range(-3, 4):
			for ox: int in range(-3, 4):
				var x2: int = cell.x + ox
				var z2: int = cell.y + oz
				if x2 >= 0 and z2 >= 0 and x2 < w and z2 < h and far[z2 * w + x2] > 0.0:
					deck[Vector2i(x2, z2)] = true
	for cell: Vector2i in deck:
		_deck[cell + area.position] = true
	# Each hole on its own.
	var seen: Dictionary[Vector2i, bool] = {}
	for start: Vector2i in deck:
		if seen.has(start):
			continue
		var hole: Array[Vector2i] = [start]
		seen[start] = true
		var k: int = 0
		while k < hole.size():
			for j: int in [0, 2, 4, 6]:
				var next: Vector2i = hole[k] + _RING[j]
				if deck.has(next) and not seen.has(next):
					seen[next] = true
					hole.append(next)
			k += 1
		if Rect2i(cells.position - area.position, cells.size).has_point(start) or hole.any(func(c: Vector2i) -> bool: return Rect2i(cells.position - area.position, cells.size).has_point(c)):
			_lay_deck(hole, area, far, w, h)


func _lay_deck(hole: Array[Vector2i], area: Rect2i, far: PackedFloat32Array, w: int, h: int) -> void:
	var sum: Vector2 = Vector2.ZERO
	for cell: Vector2i in hole:
		sum += (Vector2(cell + area.position) + Vector2(0.5, 0.5)) * Ground.CELL
	var mean: Vector2 = sum / hole.size()
	var xx: float = 0.0
	var xz: float = 0.0
	var zz: float = 0.0
	for cell: Vector2i in hole:
		var d: Vector2 = (Vector2(cell + area.position) + Vector2(0.5, 0.5)) * Ground.CELL - mean
		xx += d.x * d.x
		xz += d.x * d.y
		zz += d.y * d.y
	var u: Vector2 = Vector2.from_angle(0.5 * atan2(2.0 * xz, xx - zz))
	var v: Vector2 = u.orthogonal()
	var low: Vector2 = Vector2(INF, INF)
	var high: Vector2 = -low
	for cell: Vector2i in hole:
		var d: Vector2 = (Vector2(cell + area.position) + Vector2(0.5, 0.5)) * Ground.CELL - mean
		low = low.min(Vector2(d.dot(u), d.dot(v)))
		high = high.max(Vector2(d.dot(u), d.dot(v)))
	var long: float = PANEL_PLANKS * PLANK_STEP
	var pitch: Vector2 = Vector2(long + PANEL_SPACE, PANEL_WIDTH + PANEL_SPACE)
	var middle: Vector2 = (low + high) * 0.5
	# As many panels as fit, about; those at the sides are cut to fit.
	var count: Vector2i = Vector2i(maxi(roundi((high.x - low.x) / pitch.x - 0.25), 1), maxi(roundi((high.y - low.y) / pitch.y - 0.25), 1))
	for i: int in count.x:
		for j: int in count.y:
			var plain: Vector2 = mean + u * (middle.x + (i - (count.x - 1) * 0.5) * pitch.x) + v * (middle.y + (j - (count.y - 1) * 0.5) * pitch.y)
			var centre: Vector2 = plain + u * (chance(plain, 60) - 0.5) * 0.16 + v * (chance(plain, 61) - 0.5) * 0.16
			var turn: float = deg_to_rad((chance(plain, 62) - 0.5) * 5.0)
			var pu: Vector2 = u.rotated(turn)
			var pv: Vector2 = v.rotated(turn)
			# Each plank as long as the panel, or cut short where it would reach a wall.
			var fits: Array[Vector3] = []
			for k: int in PANEL_PLANKS:
				var p: Vector2 = centre + pu * (k - (PANEL_PLANKS - 1) * 0.5) * PLANK_STEP
				if not _deck_clear(p, area, far, w, h):
					continue
				var reach: Vector2 = Vector2.ZERO
				for side: int in 2:
					var t: float = 0.0
					while t < PANEL_WIDTH * 0.5 and _deck_clear(p + pv * (t + 0.05) * (1.0 if side == 0 else -1.0), area, far, w, h):
						t += 0.05
					reach[side] = minf(t, PANEL_WIDTH * 0.5)
				if reach.x + reach.y >= PANEL_WIDTH * 0.45:
					fits.append(Vector3(p.x, p.y, 0.0) + Vector3(pv.x, pv.y, 0.0) * (reach.x - reach.y) * 0.5 + Vector3(0.0, 0.0, reach.x + reach.y))
			if fits.size() < 3:
				continue
			for f: Vector3 in fits:
				var p: Vector2 = Vector2(f.x, f.y)
				_add_plank(p, pv, f.z - chance(p, 63) * 0.06, PLANK_STEP - PLANK_GAP, 1.5)


## Whether a deck board may reach p: on the deck, clear of the walls.
func _deck_clear(p: Vector2, area: Rect2i, far: PackedFloat32Array, w: int, h: int) -> bool:
	var cell: Vector2i = Vector2i((p / Ground.CELL).floor())
	if not _deck.has(cell) or ground.marks[cell.y * ground.cells_x + cell.x] & Ground.NO_DUCKBOARD != 0:
		return false
	var at: Vector2i = cell - area.position
	if at.x < 0 or at.y < 0 or at.x >= w or at.y >= h:
		return false
	return far[at.y * w + at.x] * Ground.CELL - Ground.CELL * 0.5 >= DECK_GAP


# --- Hand-placed runs (brief 021c) ---------------------------------------------


## Planks across each run, spaced from its start; in a trench no longer than
## it is wide. The automatic boards under a run are taken away.
func _add_hand_runs(runs: Array[PackedVector2Array]) -> void:
	if runs.is_empty():
		return
	var automatic: int = planks.size()
	for line: PackedVector2Array in runs:
		if line.size() < 2:
			continue
		var total: float = 0.0
		for k: int in line.size() - 1:
			total += line[k].distance_to(line[k + 1])
		for k: int in floori(total / PLANK_STEP):
			var s: float = (k + 0.5) * PLANK_STEP
			var p: Vector2 = _at(line, s)
			if p.x < 0.0 or p.y < 0.0 or p.x > ground.cells_x * Ground.CELL or p.y > ground.cells_z * Ground.CELL:
				continue
			var way: Vector2 = (_at(line, minf(s + 0.2, total)) - _at(line, maxf(s - 0.2, 0.0))).normalized()
			var long: float = RUN_WIDTH
			var cell: Vector2i = Vector2i((p / Ground.CELL).floor())
			if _is_floor(cell.x, cell.y) and ground.marks[cell.y * ground.cells_x + cell.x] & Ground.STYLE_MASK != 0:
				long = minf(long, _clearance(p) * 2.0 - PLANK_SHORT)
			if long > 0.3:
				_add_plank(p, way.orthogonal(), long, PLANK_STEP - PLANK_GAP, 1.0)
	var kept: Array[Plank] = []
	for k: int in planks.size():
		if k >= automatic or not _under_runs(planks[k], runs):
			kept.append(planks[k])
	planks = kept


func _under_runs(plank: Plank, runs: Array[PackedVector2Array]) -> bool:
	var middle: Vector2 = Vector2(plank.at.x, plank.at.z)
	var along: Vector2 = Vector2(plank.along.x, plank.along.z) * plank.length * 0.45
	for line: PackedVector2Array in runs:
		for p: Vector2 in [middle, middle - along, middle + along]:
			for k: int in line.size() - 1:
				if p.distance_to(Geometry2D.get_closest_point_to_segment(p, line[k], line[k + 1])) < RUN_WIDTH * 0.5 + 0.1:
					return true
	return false


# --- Ramps -------------------------------------------------------------------


func _add_ramp_planks(cells: Rect2i) -> void:
	var seen: Dictionary[Vector2i, bool] = {}
	for iz: int in range(cells.position.y, cells.end.y):
		for ix: int in range(cells.position.x, cells.end.x):
			if ground.marks[iz * ground.cells_x + ix] & Ground.RAMP != 0 and not seen.has(Vector2i(ix, iz)):
				_plank_ramp(Vector2i(ix, iz), seen)


## How the ground of a cell rises, along x and z.
func _rise(cell: Vector2i) -> Vector2:
	var n: int = ground.node(cell.x, cell.y)
	var h: PackedFloat32Array = ground.heights
	var a: float = h[n]
	var b: float = h[n + 1]
	var c: float = h[n + ground.nodes_x]
	var d: float = h[n + ground.nodes_x + 1]
	return Vector2(b + d - a - c, c + d - a - b) / (2.0 * Ground.CELL)


## Cross planks on the ramp that has this cell.
func _plank_ramp(first: Vector2i, seen: Dictionary[Vector2i, bool]) -> void:
	var todo: Array[Vector2i] = [first]
	var slope: Vector2 = Vector2.ZERO
	var ramp: Array[Vector2i] = []
	seen[first] = true
	while not todo.is_empty():
		var cell: Vector2i = todo.pop_back()
		if not ground.has_wall(cell.x, cell.y):
			var g: Vector2 = _rise(cell)
			if g.length() > 0.15:
				slope += g
				ramp.append(cell)
		for k: int in [0, 2, 4, 6]:
			var next: Vector2i = cell + _RING[k]
			if next.x >= 0 and next.y >= 0 and next.x < ground.cells_x and next.y < ground.cells_z and not seen.has(next):
				if ground.marks[next.y * ground.cells_x + next.x] & Ground.RAMP != 0:
					seen[next] = true
					todo.append(next)
	if ramp.size() < 4 or slope.length() < 0.001:
		return
	slope /= ramp.size()
	var way: Vector2 = slope.normalized()
	var across: Vector2 = way.orthogonal()
	# Planks on lines a fixed way apart, each as wide as the ramp is there.
	var step: float = PLANK_STEP / sqrt(1.0 + slope.length_squared())
	var rows: Dictionary[int, Array] = {}
	for cell: Vector2i in ramp:
		if ground.marks[cell.y * ground.cells_x + cell.x] & Ground.NO_DUCKBOARD != 0:
			continue
		var p: Vector2 = (Vector2(cell) + Vector2(0.5, 0.5)) * Ground.CELL
		for k: int in range(floori((p.dot(way) - 0.18) / step), floori((p.dot(way) + 0.18) / step) + 1):
			if not rows.has(k):
				rows[k] = []
			rows[k].append(p.dot(across))
	var spans: Dictionary[int, Vector2] = {}
	for k: int in rows:
		var sides: Array = rows[k]
		sides.sort()
		# The longest stretch with no hole in it.
		var best: Vector2 = Vector2.ZERO
		var began: float = sides[0]
		for j: int in sides.size():
			if j == sides.size() - 1 or float(sides[j + 1]) - float(sides[j]) > Ground.CELL * 1.5:
				if float(sides[j]) - began >= best.y - best.x:
					best = Vector2(began, sides[j])
				began = sides[j + 1] if j + 1 < sides.size() else 0.0
		spans[k] = best
	for k: int in spans:
		var best: Vector2 = spans[k]
		# No stubs where the rows before or after are much longer.
		var widest: float = 0.0
		for j: int in range(k - 2, k + 3):
			if spans.has(j):
				widest = maxf(widest, spans[j].y - spans[j].x)
		if best.y - best.x < widest * 0.65:
			continue
		var p: Vector2 = way * (k + 0.5) * step + across * (best.x + best.y) * 0.5
		var length: float = minf(best.y - best.x + Ground.CELL - 0.1, _clearance(p) * 2.0 - 0.12)
		if length < 0.6:
			continue
		var rise: float = clampf((ground.height_at(p + way * 0.15) - ground.height_at(p - way * 0.15)) / 0.3, -1.0, 1.0)
		_add_plank(p, across, length, PLANK_STEP - PLANK_GAP, 0.0)
		planks[planks.size() - 1].up = Vector3(-way.x * rise, 1.0, -way.y * rise).normalized()

class_name TrenchMesh
extends RefCounted
## Builds the meshes of one square of a TrenchLayout: `parts` (wood, metal),
## `bags` (sandbags) and `mud` (earth walls, banks, what is behind the boards).
## With `far` it builds the plain ones shown from a distance.
##
## A place on a wall is given along a part of the run (0 to 1), by its height
## above the floor and by how far it stands out into the trench. The top leans
## back, and at corners everything meets on the line that halves the corner.
##
## What the shaders read: UV2.x the kind of part, UV2.y its height above the
## floor (for planks: how far from the middle, 0 to 1); COLOR.r how light the
## part is, COLOR.g a number of its own, COLOR.a how open it lies (dirt gathers
## where it does not).

enum Kind { BOARD, BEAM, METAL, RUST, BAG, PLANK, MUD, PAINT }

## How far the top of a 2" board wall leans back, inches.
const LEAN: float = 0.4
## The beams' fronts stand out this far (the reference has 0.18; see ruling 6).
const BEAM_PROUD: float = 0.13
const BEAM: float = 0.2
const WAVE: float = 0.12
const WAVE_HEIGHT: float = 0.02
const METAL_SHARE: float = 0.52
const BOARD_FRONT: float = 0.04
const BOARD_THICK: float = 0.045
const BAG_OVERHANG: float = 0.12
## Top of the planks above the floor: lower than the game's overlays.
const PLANK_TOP: float = 0.035
const PLANK_THICK: float = 0.045
const MUD_BROW: float = 0.30
const MUD_BROW_HEIGHT: float = 0.22
const MUD_MAX: float = 0.145
const MUD_STEP: float = 0.14
const BANK_BUMPS: float = 0.1

var parts: ArrayMesh = null
var bags: ArrayMesh = null
var mud: ArrayMesh = null
var triangles: int = 0

var _layout: TrenchLayout
var _far: bool
var _noise: FastNoiseLite
var _wood: Faces = Faces.new()
var _cloth: Faces = Faces.new()
var _earth: Faces = Faces.new()


## Growing arrays of a mesh.
class Faces:
	extends RefCounted
	var vertices: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	var uvs: PackedVector2Array = PackedVector2Array()
	var uv2s: PackedVector2Array = PackedVector2Array()
	var colours: PackedColorArray = PackedColorArray()
	var indices: PackedInt32Array = PackedInt32Array()

	func add(v: Vector3, n: Vector3, uv: Vector2, uv2: Vector2, colour: Color) -> int:
		vertices.append(v)
		normals.append(n)
		uvs.append(uv)
		uv2s.append(uv2)
		colours.append(colour)
		return vertices.size() - 1

	## A flat four-sided face that faces towards `to`.
	func quad(p: Array[Vector3], uv: Array[Vector2], uv2: Array[Vector2], colours4: Array[Color], to: Vector3) -> void:
		var n: Vector3 = (p[2] - p[0]).cross(p[3] - p[1]).normalized()
		var same: bool = n.dot(to) > 0.0
		if not same:
			n = -n
		var first: int = vertices.size()
		for k: int in 4:
			add(p[k], n, uv[k], uv2[k], colours4[k])
		# Godot's front faces run clockwise.
		if same:
			indices.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
		else:
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])

	func mesh() -> ArrayMesh:
		if indices.is_empty():
			return null
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_TEX_UV2] = uv2s
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_INDEX] = indices
		var made: ArrayMesh = ArrayMesh.new()
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return made


static func build(layout: TrenchLayout, square: Vector2i, far: bool) -> TrenchMesh:
	var made: TrenchMesh = TrenchMesh.new()
	made._layout = layout
	made._far = far
	made._noise = FastNoiseLite.new()
	made._noise.seed = layout.seed_number
	made._noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	made._noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	made._noise.frequency = 1.0
	for run: TrenchLayout.Run in layout.runs:
		if run.square != square:
			continue
		if run.board:
			made._board_run(run)
		else:
			made._mud_run(run)
	for plank: TrenchLayout.Plank in layout.planks:
		if plank.square == square:
			made._plank(plank)
	made._banks(square)
	made.parts = made._wood.mesh()
	made.bags = made._cloth.mesh()
	made.mud = made._earth.mesh()
	made.triangles = (made._wood.indices.size() + made._cloth.indices.size() + made._earth.indices.size()) / 3
	return made


# --- Board walls -------------------------------------------------------------


## How far back the wall leans at height z of a wall `high` high.
static func _lean(z: float, high: float) -> float:
	return LEAN * high / 2.0 * z / maxf(high, 0.01)


## A place on part i of a run: t along it (0 to 1), z above the floor, d out
## into the trench.
func _point(run: TrenchLayout.Run, i: int, t: float, z: float, d: float, lean: bool = true) -> Vector3:
	var high: float = lerpf(run.height(i), run.height(i + 1), t)
	var mean: float = (run.height(i) + run.height(i + 1)) * 0.5
	if lean:
		d -= _lean(z, mean)
	var a: Vector2 = run.points[i] + run.out[i] * maxf(d, -run.back[i])
	var b: Vector2 = run.points[i + 1] + run.out[i + 1] * maxf(d, -run.back[i + 1])
	var p: Vector2 = a.lerp(b, t)
	return Vector3(p.x, lerpf(run.floors[i], run.floors[i + 1], t) + z * high / maxf(mean, 0.01), p.y)


static func _flat(p: Vector2) -> Vector3:
	return Vector3(p.x, 0.0, p.y)


func _board_run(run: TrenchLayout.Run) -> void:
	var all_boards: bool = _layout.chance(run.points[0], 60) < 0.12
	for i: int in run.points.size() - 1:
		var length: float = run.points[i].distance_to(run.points[i + 1])
		if length < 0.02:
			continue
		_behind(run, i)
		if _far:
			_far_part(run, i, length)
		else:
			_near_part(run, i, length, all_boards)
	if not _far:
		_corner_beams(run)
	_bag_row(run)


## The earth behind the boards: from the floor up the leaning face and back
## under the sandbags. It fills what the boards leave open.
func _behind(run: TrenchLayout.Run, i: int) -> void:
	var high: float = (run.height(i) + run.height(i + 1)) * 0.5
	var lean: float = _lean(high, high)
	var rows: Array[Vector2] = [Vector2(0.25, -0.012), Vector2(-0.015, -0.012), Vector2(-0.015 - lean, high - 0.03), Vector2(-BOARD_CUT_COVER, high - 0.03)]
	var d: Vector2 = run.part_direction(i)
	var into: Vector3 = _flat(Vector2(-d.y, d.x))
	for k: int in 3:
		var p: Array[Vector3] = []
		var shade: float = [1.0, 0.75, 0.6][k]
		for corner: Vector3 in [Vector3(0, rows[k].x, rows[k].y), Vector3(1, rows[k].x, rows[k].y), Vector3(1, rows[k + 1].x, rows[k + 1].y), Vector3(0, rows[k + 1].x, rows[k + 1].y)]:
			var at: Vector3 = _point(run, i, corner.x, corner.z, corner.y, false)
			if corner.y > 0.2 or corner.y < -0.8:
				at.y = _under(Vector2(at.x, at.z), at.y)
			p.append(at)
		_plain(_earth, p, Kind.MUD, shade, into if k == 1 else Vector3.UP)


const BOARD_CUT_COVER: float = 0.85


func _plain(faces: Faces, p: Array[Vector3], kind: Kind, open: float, to: Vector3) -> void:
	var uv2: Vector2 = Vector2(kind, 1.0)
	var c: Color = Color(0.5, 0.5, 0.5, open)
	faces.quad(p, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [uv2, uv2, uv2, uv2], [c, c, c, c], to)


## From far away a part is a metal band, a board band and the beams' fronts.
func _far_part(run: TrenchLayout.Run, i: int, length: float) -> void:
	var high: float = (run.height(i) + run.height(i + 1)) * 0.5
	var mid: float = high * METAL_SHARE
	var from: Vector2 = run.points[i]
	_panel(run, i, Vector2(0, 1), 0.0, mid, 0.05, Kind.METAL, length)
	_panel(run, i, Vector2(0, 1), mid, high, BOARD_FRONT, Kind.BOARD, length)
	var bays: int = maxi(roundi(length / 1.05), 1)
	var half: float = BEAM * 0.5 / length
	for k: int in range(0, bays):
		var t: float = float(k) / bays
		if t - half < 0.0:
			t = half
		if 2.0 * half < 1.0:
			_panel(run, i, Vector2(t - half, t + half), 0.0, high, BEAM_PROUD, Kind.BEAM, length, _layout.chance(from, 70 + k))


## A flat panel of part i between two places along it and two heights.
func _panel(run: TrenchLayout.Run, i: int, t: Vector2, z0: float, z1: float, d: float, kind: Kind, length: float, own: float = 0.5) -> void:
	var p: Array[Vector3] = [_point(run, i, t.x, z0, d), _point(run, i, t.y, z0, d), _point(run, i, t.y, z1, d), _point(run, i, t.x, z1, d)]
	var uv: Array[Vector2] = []
	for corner: Vector2 in [Vector2(t.x, z0), Vector2(t.y, z0), Vector2(t.y, z1), Vector2(t.x, z1)]:
		var s: float = corner.x * length
		match kind:
			Kind.METAL, Kind.RUST:
				uv.append(Vector2(corner.y / (WAVE * 16.0), s / (WAVE * 16.0) + own))
			Kind.BEAM:
				uv.append(Vector2(s / 3.4 + own, 1.075 - corner.y * 0.294))
			_:
				uv.append(Vector2(s / 5.8 + own, corner.y / 0.2 / 29.0))
	var d2: Vector2 = run.part_direction(i)
	var a: float = 0.85 if kind != Kind.BEAM else 1.0
	var light: Color = Color(0.5, own, 0.5, a)
	_wood.quad(p, uv, [Vector2(kind, z0), Vector2(kind, z0), Vector2(kind, z1), Vector2(kind, z1)], [light, light, light, light], _flat(Vector2(-d2.y, d2.x)))


func _near_part(run: TrenchLayout.Run, i: int, length: float, all_boards: bool) -> void:
	var high: float = (run.height(i) + run.height(i + 1)) * 0.5
	var bays: int = maxi(roundi(length / 1.05), 1)
	var mid: float = 0.0 if all_boards else high * METAL_SHARE
	var from: Vector2 = run.points[i]
	## Per bay, the heights its boards start at and where some are missing.
	var starts: PackedFloat32Array = PackedFloat32Array()
	var holes: Array[Vector2] = []
	for k: int in bays:
		var t: Vector2 = Vector2(float(k) / bays, float(k + 1) / bays)
		var luck: float = _layout.chance(from, 80 + k)
		var full_metal: bool = luck < 0.04
		starts.append(high if full_metal else mid)
		var metal_top: float = high if full_metal else mid
		if metal_top > 0.0:
			var rust: bool = _layout.chance(from, 100 + k) < 0.08
			_sheet(run, i, t, metal_top, Kind.RUST if rust else Kind.METAL, length)
		if luck >= 0.04 and luck < 0.09:
			var rows: int = 1 + int(_layout.chance(from, 120 + k) * 2.99)
			var low: float = lerpf(mid + 0.1, maxf(high - 0.2 * rows, mid + 0.1), _layout.chance(from, 140 + k))
			holes.append(Vector2(low, low + 0.2 * rows))
		else:
			holes.append(Vector2(INF, INF))
		if luck >= 0.09 and luck < 0.125 and length / bays > 0.6:
			var up: bool = _layout.chance(from, 150 + k) < 0.5
			_brace(run, i, t, high, length, up)
		elif luck >= 0.125 and luck < 0.15 and length / bays > 0.7:
			_cross(run, i, (t.x + t.y) * 0.5, mid + (high - mid) * 0.5, minf(high - mid, 0.8) * 0.42, length)
		if k > 0:
			_beam(run, i, t.x, high)
	_boards(run, i, length, high, starts, holes)


## A corrugated sheet from the floor to z = top; the waves go up it.
func _sheet(run: TrenchLayout.Run, i: int, t: Vector2, top: float, kind: Kind, length: float) -> void:
	var steps: int = maxi(roundi(top / WAVE), 1) * 4
	var d2: Vector2 = run.part_direction(i)
	var into: Vector3 = _flat(Vector2(-d2.y, d2.x))
	var own: float = _layout.chance(run.points[i], 160 + int(t.x * 40.0))
	var first: int = _wood.vertices.size()
	for k: int in steps + 1:
		var z: float = top * k / steps
		var angle: float = TAU * k / 4.0
		var n: Vector3 = (into - Vector3.UP * cos(angle) * WAVE_HEIGHT * TAU / WAVE + Vector3.UP * 0.2).normalized()
		# The valleys lie deeper in the dirt.
		var c: Color = Color(lerpf(0.42, 0.58, own), own, 0.5, 0.9 + 0.1 * sin(angle))
		for side: int in 2:
			var along: float = t.x if side == 0 else t.y
			var p: Vector3 = _point(run, i, along, z, 0.05 + WAVE_HEIGHT * sin(angle))
			_wood.add(p, n, Vector2(z / (WAVE * 16.0) + own, along * length / (WAVE * 16.0) + own), Vector2(kind, z), c)
	for k: int in steps:
		var v: int = first + k * 2
		# Seen from the trench, t grows to the left.
		_wood.indices.append_array([v, v + 2, v + 1, v + 1, v + 2, v + 3] if _turns_right(v, into) else [v, v + 1, v + 2, v + 1, v + 3, v + 2])


## Whether the triangle (v, v + 2, v + 1) is a front face seen from `to`.
func _turns_right(v: int, to: Vector3) -> bool:
	var a: Vector3 = _wood.vertices[v]
	return (_wood.vertices[v + 2] - a).cross(_wood.vertices[v + 1] - a).dot(to) < 0.0


func _boards(run: TrenchLayout.Run, i: int, length: float, high: float, starts: PackedFloat32Array, holes: Array[Vector2]) -> void:
	var from: Vector2 = run.points[i]
	var bays: int = starts.size()
	var low: float = INF
	for k: int in bays:
		low = minf(low, starts[k])
	if low >= high - 0.1:
		return
	var row: int = 0
	var z: float = maxf(low - 0.04, 0.0)
	while z < high - 0.03:
		var tall: float = lerpf(0.17, 0.23, _layout.chance(from, 200 + row))
		var gap: float = 0.012 * _layout.chance(from, 230 + row)
		var top: float = minf(z + tall, high + 0.02)
		# Boards end to end, the first one cut short, where no bay leaves them out.
		var s: float = -0.6 * _layout.chance(from, 260 + row)
		var n: int = 0
		while s < length:
			var own: float = _layout.chance(from, 300 + row * 16 + n)
			var long: float = lerpf(0.9, 2.1, own)
			var began: float = -1.0
			for k: int in bays + 1:
				var gone: bool = k == bays or z + 0.05 < starts[k] - 0.05 or (z >= holes[k].x - 0.1 and z < holes[k].y - 0.1)
				var lo: float = maxf(s + 0.006, length * k / bays)
				if not gone and began < 0.0 and lo < minf(s + long, length * (k + 1) / bays):
					began = lo
				if began >= 0.0 and (gone or (k < bays and s + long <= length * (k + 1) / bays)):
					var end: float = minf(s + long - 0.006, length * (k if gone else k + 1) / bays)
					if end - began > 0.03:
						_board(run, i, Vector2(began, end) / length, Vector2(z, top - gap), length, own, row)
					began = -1.0
					if not gone:
						break
			s += long
			n += 1
		z += tall
		row += 1


func _board(run: TrenchLayout.Run, i: int, t: Vector2, z: Vector2, length: float, own: float, row: int) -> void:
	var roll: float = (_layout.chance(Vector2(own * 37.0, row), 5) - 0.5) * 0.006
	var front: float = BOARD_FRONT - 0.005 * _layout.chance(Vector2(own * 91.0, row), 6)
	var d2: Vector2 = run.part_direction(i)
	var into: Vector3 = _flat(Vector2(-d2.y, d2.x))
	var along: Vector3 = _flat(d2)
	var f: Array[Vector3] = [
		_point(run, i, t.x, z.x, front + roll), _point(run, i, t.y, z.x, front + roll),
		_point(run, i, t.y, z.y, front - roll), _point(run, i, t.x, z.y, front - roll),
	]
	var b: Array[Vector3] = [
		_point(run, i, t.x, z.x, front - BOARD_THICK), _point(run, i, t.y, z.x, front - BOARD_THICK),
		_point(run, i, t.y, z.y, front - BOARD_THICK), _point(run, i, t.x, z.y, front - BOARD_THICK),
	]
	var strip: float = floorf(_layout.chance(Vector2(own * 53.0, row), 7) * 29.0)
	var u: Vector2 = t * length / 5.8 + Vector2(own, own) * 3.0
	var v0: float = (strip + 0.94) / 29.0
	var v1: float = (strip + 0.06) / 29.0
	var lit: Color = Color(lerpf(0.36, 0.6, own), own, 0.5, 1.0)
	var dark: Color = Color(lit.r, own, 0.5, 0.75)
	var low: Vector2 = Vector2(Kind.BOARD, z.x)
	var top: Vector2 = Vector2(Kind.BOARD, z.y)
	_wood.quad(f, [Vector2(u.x, v0), Vector2(u.y, v0), Vector2(u.y, v1), Vector2(u.x, v1)], [low, low, top, top], [lit, lit, lit, lit], into)
	var edge: Array[Vector2] = [Vector2(u.x, v0), Vector2(u.y, v0), Vector2(u.y, v0 - 0.008), Vector2(u.x, v0 - 0.008)]
	_wood.quad([f[0], f[1], b[1], b[0]], edge, [low, low, low, low], [dark, dark, dark, dark], Vector3.DOWN)
	_wood.quad([f[3], f[2], b[2], b[3]], edge, [top, top, top, top], [dark, dark, dark, dark], Vector3.UP)
	_wood.quad([f[0], f[3], b[3], b[0]], edge, [low, top, top, low], [dark, dark, dark, dark], -along)
	_wood.quad([f[1], f[2], b[2], b[1]], edge, [low, top, top, low], [dark, dark, dark, dark], along)


## A beam: a box round the line from `foot` to `head`.
func _box(foot: Vector3, head: Vector3, across: Vector3, into: Vector3, wide: float, deep: float, z: Vector2, own: float, kind: Kind = Kind.BEAM) -> void:
	var w: Vector3 = across * wide * 0.5
	var back: Vector3 = -into * deep
	var f: Array[Vector3] = [foot - w, foot + w, head + w, head - w]
	var lit: Color = Color(lerpf(0.4, 0.6, own), own, 0.5, 1.0)
	var dark: Color = Color(lit.r, own, 0.5, 0.7)
	var v: Vector2 = Vector2(1.075, 1.075 - foot.distance_to(head) * 0.294)
	if v.y < 0.487:
		v.y = 0.487
	var u: float = own * 5.0
	var wu: float = wide / 3.4
	var low: Vector2 = Vector2(kind, z.x)
	var top: Vector2 = Vector2(kind, z.y)
	var uv: Array[Vector2] = [Vector2(u, v.x), Vector2(u + wu, v.x), Vector2(u + wu, v.y), Vector2(u, v.y)]
	_wood.quad(f, uv, [low, low, top, top], [lit, lit, lit, lit], into)
	_wood.quad([f[0], f[0] + back, f[3] + back, f[3]], uv, [low, low, top, top], [lit, dark, dark, lit], -across)
	_wood.quad([f[1], f[1] + back, f[2] + back, f[2]], uv, [low, low, top, top], [lit, dark, dark, lit], across)
	_wood.quad([f[3], f[2], f[2] + back, f[3] + back], [uv[0], uv[1], uv[1], uv[0]], [top, top, top, top], [dark, dark, dark, dark], Vector3.UP)


func _beam(run: TrenchLayout.Run, i: int, t: float, high: float) -> void:
	var d2: Vector2 = run.part_direction(i)
	var foot: Vector3 = _point(run, i, t, 0.0, BEAM_PROUD) - Vector3.UP * 0.05
	var head: Vector3 = _point(run, i, t, high, BEAM_PROUD)
	var own: float = _layout.chance(Vector2(foot.x, foot.z), 61)
	_box(foot, head, _flat(d2), _flat(Vector2(-d2.y, d2.x)), lerpf(0.19, 0.21, own), BEAM, Vector2(0.0, high), own)


## A beam on every corner, turned halfway; none where a ramp begins.
func _corner_beams(run: TrenchLayout.Run) -> void:
	var last: int = run.points.size() - 1
	var before: float = INF
	for k: int in last + 1:
		if k > 0:
			before += run.points[k].distance_to(run.points[k - 1])
		if k == last and run.ends == TrenchLayout.Join.BOARD:
			continue
		if (k == 0 and run.starts == TrenchLayout.Join.RAMP) or (k == last and run.ends == TrenchLayout.Join.RAMP):
			continue
		if before < 0.4 and absf(run.turns[k]) < 0.35:
			continue
		before = 0.0
		var high: float = run.height(k)
		if high < TrenchLayout.MIN_BOARD_HEIGHT * 0.8:
			continue
		var into: Vector2 = run.out[k].normalized()
		var own: float = _layout.chance(run.points[k], 62)
		var foot: Vector2 = run.points[k] + into * BEAM_PROUD
		var head: Vector2 = run.points[k] + run.out[k] * -minf(_lean(high, high), run.back[k]) + into * BEAM_PROUD
		var across: Vector2 = Vector2(into.y, -into.x)
		_box(
			Vector3(foot.x, run.floors[k] - 0.05, foot.y), Vector3(head.x, run.tops[k], head.y), _flat(across), _flat(into),
			lerpf(0.19, 0.21, own), BEAM, Vector2(0.0, high), own
		)


func _brace(run: TrenchLayout.Run, i: int, t: Vector2, high: float, length: float, up: bool) -> void:
	var edge: float = 0.15 / length
	var a: Vector3 = _point(run, i, (t.x + edge) if up else (t.y - edge), 0.1, 0.11)
	var b: Vector3 = _point(run, i, (t.y - edge) if up else (t.x + edge), high - 0.1, 0.11)
	var d2: Vector2 = run.part_direction(i)
	var into: Vector3 = _flat(Vector2(-d2.y, d2.x))
	_box(a, b, (b - a).normalized().cross(into).normalized(), into, 0.14, 0.08, Vector2(0.1, high - 0.1), _layout.chance(run.points[i], 63))


## A worn painted cross.
func _cross(run: TrenchLayout.Run, i: int, t: float, z: float, reach: float, length: float) -> void:
	for bar: int in 2:
		var dt: float = (reach * 0.62 if bar == 0 else 0.055) / length
		var dz: float = 0.055 if bar == 0 else reach
		var zc: float = z + (reach * 0.25 if bar == 0 else 0.0)
		_panel(run, i, Vector2(t - dt, t + dt), zc - dz, zc + dz, BOARD_FRONT + 0.006 + 0.001 * bar, Kind.PAINT, length, 0.3)


# --- Sandbags ----------------------------------------------------------------


## One row of sandbags along the top of a board run, bent with it, cut where
## two rows meet at a sharp corner and where the row ends.
func _bag_row(run: TrenchLayout.Run) -> void:
	var last: int = run.points.size() - 1
	var from: int = 0
	for k: int in range(1, last + 1):
		if k == last or absf(run.turns[k]) > 0.7:
			_bag_stretch(run, from, k)
			from = k


func _bag_stretch(run: TrenchLayout.Run, from: int, to: int) -> void:
	var line: PackedVector2Array = run.points.slice(from, to + 1)
	var out: PackedVector2Array = run.out.slice(from, to + 1)
	var last: int = line.size() - 1
	var along: PackedFloat32Array = PackedFloat32Array([0.0])
	for k: int in last:
		along.append(along[k] + line[k].distance_to(line[k + 1]))
	var total: float = along[last]
	# At a sharp corner the row runs on straight and is cut on the halving line.
	var cuts: Array[Vector3] = []
	var more: Vector2 = Vector2.ZERO
	for end: int in 2:
		var k: int = from if end == 0 else to
		var at: int = 0 if end == 0 else last
		var d: Vector2 = run.part_direction(from if end == 0 else to - 1)
		var sharp: bool = absf(run.turns[k]) > 0.7
		var normal: Vector2 = d if end == 0 else -d
		if sharp:
			var middle: Vector2 = run.out[k].normalized()
			var edge: Vector2 = Vector2(middle.y, -middle.x)
			normal = edge if edge.dot(normal) > 0.0 else -edge
			out[at] = Vector2(-d.y, d.x)
			if run.turns[k] > 0.0:
				more[end] = minf(1.3, 1.1 * tan(minf(run.turns[k], 2.4) * 0.5) + 0.05)
			else:
				more[end] = 0.1
		# Keep what is on the normal's side of the point.
		cuts.append(Vector3(normal.x, normal.y, normal.dot(line[at])))
	if _far:
		_far_bags(run, line, out, from)
		return
	var bag: TrenchParts.Bags = TrenchParts.bags()
	var s: float = -more.x
	var n: int = 0
	while s < total + more.y:
		var own: float = _layout.chance(line[0] + Vector2(n, 0.0), 65)
		var tall: float = lerpf(0.92, 1.08, own)
		var slip: float = (_layout.chance(line[0] + Vector2(n, 0.0), 66) - 0.5) * 0.05
		var cut_first: bool = s < more.x + 0.9
		var cut_last: bool = s + bag.length > total - more.y - 0.9
		var shape: PackedVector3Array = PackedVector3Array()
		var turned: PackedVector3Array = PackedVector3Array()
		shape.resize(bag.vertices.size())
		turned.resize(bag.vertices.size())
		for k: int in bag.vertices.size():
			var v: Vector3 = bag.vertices[k]
			var at: float = s + v.x
			var part: int = 0
			while part < last - 1 and at > along[part + 1]:
				part += 1
			var t: float = (at - along[part]) / maxf(along[part + 1] - along[part], 0.001)
			var mean: float = lerpf(run.height(from + part), run.height(from + part + 1), clampf(t, 0.0, 1.0))
			var d: float = BAG_OVERHANG - _lean(mean, mean) - v.z + slip
			var a: Vector2 = line[part] + out[part] * d
			var b: Vector2 = line[part + 1] + out[part + 1] * d
			var flat_d: Vector2 = line[part + 1] - line[part]
			flat_d = flat_d.normalized()
			var p: Vector2 = a.lerp(b, t) if t >= 0.0 and t <= 1.0 else (a + flat_d * (at - along[part]) if t < 0.0 else b + flat_d * (at - along[part + 1]))
			var y: float = lerpf(run.tops[from + part], run.tops[from + part + 1], clampf(t, 0.0, 1.0))
			shape[k] = Vector3(p.x, y - TrenchParts.BAG_SUNK + v.y * tall, p.y)
			var m: Vector3 = bag.normals[k]
			turned[k] = Vector3(flat_d.x * m.x + flat_d.y * m.z, m.y, flat_d.y * m.x - flat_d.x * m.z)
		var c: Color = Color(lerpf(0.42, 0.58, own), own, 0.5, 1.0)
		if cut_first or cut_last:
			var use: Array[Vector3] = []
			if cut_first:
				use.append(cuts[0])
			if cut_last:
				use.append(cuts[1])
			_cut_bags(bag, shape, turned, use, c)
		else:
			var first: int = _cloth.vertices.size()
			_cloth.vertices.append_array(shape)
			_cloth.normals.append_array(turned)
			_cloth.uvs.append_array(bag.uvs)
			for k: int in shape.size():
				_cloth.uv2s.append(Vector2(Kind.BAG, 2.0))
				_cloth.colours.append(Color(c.r, c.g, c.b, bag.open[k]))
			for k: int in bag.indices:
				_cloth.indices.append(first + k)
		s += bag.length
		n += 1


## Adds the triangles of a placed module, cut off along upright planes.
func _cut_bags(bag: TrenchParts.Bags, shape: PackedVector3Array, turned: PackedVector3Array, cuts: Array[Vector3], c: Color) -> void:
	var rims: Array[Array] = [[], []]
	for k: int in range(0, bag.indices.size(), 3):
		# Each corner: [place, normal, uv, open].
		var face: Array[Array] = []
		for j: int in 3:
			var v: int = bag.indices[k + j]
			face.append([shape[v], turned[v], bag.uvs[v], bag.open[v]])
		for w: int in cuts.size():
			var cut: Vector3 = cuts[w]
			var kept: Array[Array] = []
			for j: int in face.size():
				var a: Array = face[j]
				var b: Array = face[(j + 1) % face.size()]
				var da: float = a[0].x * cut.x + a[0].z * cut.y - cut.z
				var db: float = b[0].x * cut.x + b[0].z * cut.y - cut.z
				if da >= 0.0:
					kept.append(a)
				if (da >= 0.0) != (db >= 0.0):
					var t: float = da / (da - db)
					var edge: Array = [a[0].lerp(b[0], t), a[1].lerp(b[1], t), a[2].lerp(b[2], t), lerpf(a[3], b[3], t)]
					kept.append(edge)
					rims[w].append(edge)
			face = kept
			if face.size() < 3:
				break
		if face.size() < 3:
			continue
		var first: int = _cloth.vertices.size()
		for corner: Array in face:
			_cloth.add(corner[0], corner[1], corner[2], Vector2(Kind.BAG, 2.0), Color(c.r, c.g, c.b, corner[3]))
		for j: int in range(1, face.size() - 1):
			_cloth.indices.append_array([first, first + j, first + j + 1])
	# Close what was cut open.
	for w: int in cuts.size():
		var rim: Array = rims[w]
		if rim.size() < 6:
			continue
		var middle: Vector3 = Vector3.ZERO
		for e: Array in rim:
			middle += e[0]
		middle /= rim.size()
		var n: Vector3 = Vector3(-cuts[w].x, 0.0, -cuts[w].y)
		for j: int in range(0, rim.size() - 1, 2):
			var a: Vector3 = rim[j][0]
			var b: Vector3 = rim[j + 1][0]
			var first: int = _cloth.add(middle, n, rim[j][2], Vector2(Kind.BAG, 2.0), Color(c.r, c.g, c.b, 0.6))
			_cloth.add(a, n, rim[j][2], Vector2(Kind.BAG, 2.0), Color(c.r, c.g, c.b, 0.6))
			_cloth.add(b, n, rim[j + 1][2], Vector2(Kind.BAG, 2.0), Color(c.r, c.g, c.b, 0.6))
			if (a - middle).cross(b - middle).dot(n) < 0.0:
				_cloth.indices.append_array([first, first + 1, first + 2])
			else:
				_cloth.indices.append_array([first, first + 2, first + 1])


## From far away the row is a rounded strip, dark between the bags.
func _far_bags(run: TrenchLayout.Run, line: PackedVector2Array, out: PackedVector2Array, from: int) -> void:
	var bag: TrenchParts.Bags = TrenchParts.bags()
	var rows: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.1, 0.2), Vector2(0.68, 0.2), Vector2(0.79, 0.0)]
	for k: int in line.size() - 1:
		var lean: float = _lean(run.height(from + k), run.height(from + k))
		var length: float = line[k].distance_to(line[k + 1])
		var count: int = maxi(roundi(length / bag.each), 1)
		for j: int in count:
			var t0: float = (j + 0.06) / count
			var t1: float = (j + 0.94) / count
			var own: float = _layout.chance(line[k], 67 + j)
			var c: Color = Color(lerpf(0.42, 0.58, own), own, 0.5, 0.95)
			for r: int in 3:
				var p: Array[Vector3] = []
				for corner: Vector3 in [Vector3(t0, rows[r].x, rows[r].y), Vector3(t1, rows[r].x, rows[r].y), Vector3(t1, rows[r + 1].x, rows[r + 1].y), Vector3(t0, rows[r + 1].x, rows[r + 1].y)]:
					var d: float = BAG_OVERHANG - lean - corner.y
					var q: Vector2 = (line[k] + out[k] * d).lerp(line[k + 1] + out[k + 1] * d, corner.x)
					p.append(Vector3(q.x, lerpf(run.tops[from + k], run.tops[from + k + 1], corner.x) - TrenchParts.BAG_SUNK + corner.z, q.y))
				var uv: Array[Vector2] = [bag.far_uv, bag.far_uv, bag.far_uv, bag.far_uv]
				var d2: Vector2 = (line[k + 1] - line[k]).normalized()
				var into: Vector3 = _flat(Vector2(-d2.y, d2.x))
				var two: Vector2 = Vector2(Kind.BAG, 2.0)
				_cloth.quad(p, uv, [two, two, two, two], [c, c, c, c], [into, Vector3.UP, -into][r])


# --- Mud ---------------------------------------------------------------------


## Just under the ground at p, if that is near the height y.
func _under(p: Vector2, y: float) -> float:
	var h: float = _layout.ground.height_at(p)
	return minf(h - 0.02, y + 0.3) if absf(h - y) < 1.4 else y


## How far the mud stands out at a place, inches: lumps, and a slumped foot.
func _lumps(p: Vector3, z: float) -> float:
	var big: float = _noise.get_noise_3dv(p * 0.5)
	var mid: float = _noise.get_noise_3dv(p * 1.6 + Vector3(40, 0, 0))
	var small: float = _noise.get_noise_3dv(p * 4.5 + Vector3(0, 70, 0))
	var h: float = maxf(0.0, 1.0 - z / 0.35)
	return minf(big * 0.07 + mid * 0.055 + small * 0.025 + h * h * 0.06, MUD_MAX)


## An earth wall: upright, lumpy, its top rounded over into the ground.
func _mud_run(run: TrenchLayout.Run) -> void:
	var step: float = 0.7 if _far else MUD_STEP
	var total: float = 0.0
	for i: int in run.points.size() - 1:
		total += run.points[i].distance_to(run.points[i + 1])
	var columns: Array[Vector2] = []
	var along: PackedFloat32Array = PackedFloat32Array()
	var s: float = 0.0
	for i: int in run.points.size() - 1:
		var length: float = run.points[i].distance_to(run.points[i + 1])
		var count: int = maxi(roundi(length / step), 1)
		for k: int in range(0, count):
			columns.append(Vector2(i, float(k) / count))
			along.append(s + length * k / count)
		s += length
	columns.append(Vector2(run.points.size() - 2, 1.0))
	along.append(total)
	var face_rows: int = 3 if _far else 11
	var brow_rows: int = 2 if _far else 4
	var rows: int = 2 + face_rows + brow_rows + 1
	var grid: PackedVector3Array = PackedVector3Array()
	var open: PackedFloat32Array = PackedFloat32Array()
	for c: int in columns.size():
		var i: int = int(columns[c].x)
		var t: float = columns[c].y
		var high: float = maxf(lerpf(run.height(i), run.height(i + 1), t), 0.02)
		var small: float = clampf(high, 0.0, 1.0)
		# Next to a board wall it leans back with it.
		var lean: float = 0.0
		if run.starts == TrenchLayout.Join.BOARD:
			lean = maxf(lean, 1.0 - smoothstep(0.0, 0.6, along[c]))
		if run.ends == TrenchLayout.Join.BOARD:
			lean = maxf(lean, 1.0 - smoothstep(0.0, 0.6, total - along[c]))
		lean *= _lean(high, high)
		var out: Vector2 = run.out[i].lerp(run.out[i + 1], t)
		var back: float = lerpf(run.back[i], run.back[i + 1], t)
		var brow_at: float = high - MUD_BROW_HEIGHT * small
		for r: int in rows:
			var z: float
			var d: float = 0.0
			var bumps: float = small
			if r == 0:
				z = -0.012
				d = 0.28
				bumps = 0.0
			elif r == 1:
				z = -0.03
			elif r < 2 + face_rows:
				z = brow_at * (r - 1) / face_rows
			elif r < 2 + face_rows + brow_rows:
				var share: float = float(r - 1 - face_rows) / brow_rows
				z = brow_at + MUD_BROW_HEIGHT * small * sin(share * PI * 0.5)
				d = -MUD_BROW * small * (1.0 - cos(share * PI * 0.5))
				bumps *= 1.0 - share
			else:
				z = high - 0.03
				d = -0.8 if high > 0.1 else -0.1
				bumps = 0.0
			d -= lean * clampf(z / high, 0.0, 1.0)
			var at: Vector2 = run.points[i].lerp(run.points[i + 1], t)
			var y: float = lerpf(run.floors[i], run.floors[i + 1], t) + z
			if bumps > 0.0:
				var lump: float = _lumps(Vector3(at.x, y, at.y), maxf(z, 0.0)) * bumps
				d += lump
				if r >= 2 + face_rows:
					y += lump * 0.5
			at += out * maxf(d, -back)
			if r == 0 or r == rows - 1:
				y = _under(at, y)
			grid.append(Vector3(at.x, y, at.y))
			open.append(lerpf(0.7, 1.0, clampf(z / 0.4, 0.0, 1.0)))
	_add_grid(_earth, grid, open, rows, Kind.MUD)


## A grid of points as a smooth surface; columns run along the wall, rows up
## it, its front towards the trench.
static func _add_grid(faces: Faces, grid: PackedVector3Array, open: PackedFloat32Array, rows: int, kind: Kind) -> void:
	var columns: int = grid.size() / rows
	var first: int = faces.vertices.size()
	for c: int in columns:
		for r: int in rows:
			var along: Vector3 = grid[mini(c + 1, columns - 1) * rows + r] - grid[maxi(c - 1, 0) * rows + r]
			var up: Vector3 = grid[c * rows + mini(r + 1, rows - 1)] - grid[c * rows + maxi(r - 1, 0)]
			faces.add(grid[c * rows + r], up.cross(along).normalized() * -1.0, Vector2.ZERO, Vector2(kind, 1.0), Color(0.5, 0.5, 0.5, open[c * rows + r]))
	for c: int in columns - 1:
		for r: int in rows - 1:
			var a: int = first + c * rows + r
			var b: int = a + rows
			faces.indices.append_array([a, a + 1, b, b, a + 1, b + 1])


## Bank slopes: the ground there with lumps, finer than the ground's own.
func _banks(square: Vector2i) -> void:
	var ground: Ground = _layout.ground
	var split: int = 1 if _far else 2
	var from: Vector2i = square * GroundMesh.CHUNK
	var known: Dictionary[Vector2i, Vector3] = {}
	for iz: int in range(from.y, mini(from.y + GroundMesh.CHUNK, ground.cells_z)):
		for ix: int in range(from.x, mini(from.x + GroundMesh.CHUNK, ground.cells_x)):
			if ground.marks[iz * ground.cells_x + ix] & Ground.STYLE_MASK != Ground.Style.BANK or not is_bank(ground, ix, iz):
				continue
			var first: int = _earth.vertices.size()
			for v: int in split + 1:
				for u: int in split + 1:
					var at: Vector2i = Vector2i(ix * split + u, iz * split + v)
					var du: Vector3 = _bank_at(known, at + Vector2i(1, 0), split) - _bank_at(known, at - Vector2i(1, 0), split)
					var dv: Vector3 = _bank_at(known, at + Vector2i(0, 1), split) - _bank_at(known, at - Vector2i(0, 1), split)
					_earth.add(_bank_at(known, at, split), dv.cross(du).normalized(), Vector2.ZERO, Vector2(Kind.MUD, 1.0), Color(0.5, 0.5, 0.5, 1.0))
			for v: int in split:
				for u: int in split:
					var a: int = first + v * (split + 1) + u
					var b: int = a + split + 1
					_earth.indices.append_array([a, a + 1, b + 1, a, b + 1, b])


func _bank_at(known: Dictionary[Vector2i, Vector3], at: Vector2i, split: int) -> Vector3:
	if not known.has(at):
		known[at] = _bank_point(_layout.ground, Vector2(at) / split)
	return known[at]


## Whether this cell is a bank's slope drawn here instead of by the ground.
static func is_bank(ground: Ground, ix: int, iz: int) -> bool:
	if ix < 0 or iz < 0 or ix >= ground.cells_x or iz >= ground.cells_z:
		return false
	var mark: int = ground.marks[iz * ground.cells_x + ix]
	return mark & Ground.STYLE_MASK == Ground.Style.BANK and mark & Ground.RAMP == 0 and not ground.has_wall(ix, iz) and not ground.is_flat(ix, iz)


## A point of a bank, in cells. The lumps fade out towards other ground.
func _bank_point(ground: Ground, p: Vector2) -> Vector3:
	var at: Vector2 = p * Ground.CELL
	var y: float = ground.height_at(at)
	var cell: Vector2i = Vector2i(p.floor())
	var f: Vector2 = p - Vector2(cell)
	var fade: float = lerpf(
		lerpf(_bank_corner(ground, cell.x, cell.y), _bank_corner(ground, cell.x + 1, cell.y), f.x),
		lerpf(_bank_corner(ground, cell.x, cell.y + 1), _bank_corner(ground, cell.x + 1, cell.y + 1), f.x), f.y
	)
	if fade > 0.0:
		var q: Vector3 = Vector3(at.x, y, at.y)
		y += fade * BANK_BUMPS * clampf(_noise.get_noise_3dv(q * 0.6) * 0.8 + _noise.get_noise_3dv(q * 1.8) * 0.8 + _noise.get_noise_3dv(q * 4.5) * 0.3, -1.0, 1.0)
	return Vector3(at.x, y, at.y)


static func _bank_corner(ground: Ground, x: int, z: int) -> float:
	return 1.0 if is_bank(ground, x, z) and is_bank(ground, x - 1, z) and is_bank(ground, x, z - 1) and is_bank(ground, x - 1, z - 1) else 0.0


# --- Planks ------------------------------------------------------------------


func _plank(plank: TrenchLayout.Plank) -> void:
	var across: Vector3 = plank.up.cross(plank.along).normalized()
	var half: Vector3 = plank.along * plank.length * 0.5
	var side: Vector3 = across * plank.width * 0.5
	var top: Vector3 = plank.at + plank.up * PLANK_TOP
	var down: Vector3 = -plank.up * PLANK_THICK
	var own: float = _layout.chance(Vector2(plank.at.x, plank.at.z), 68)
	var strip: float = floorf(own * 29.0)
	var u: Vector2 = Vector2(own * 7.0, own * 7.0 + plank.length / 5.8)
	var v: Vector2 = Vector2(strip + 0.06, strip + 0.94) / 29.0
	var lit: Color = Color(lerpf(0.4, 0.6, _layout.chance(Vector2(plank.at.x, plank.at.z), 69)), own, 0.5, 1.0)
	var dark: Color = Color(lit.r, own, 0.5, 0.75)
	var p: Array[Vector3] = [top - half - side, top + half - side, top + half + side, top - half + side]
	# UV2.y from -1 to 1 along the plank: the middle is trodden full of mud.
	var ends: Array[Vector2] = [Vector2(Kind.PLANK, -1.0), Vector2(Kind.PLANK, 1.0), Vector2(Kind.PLANK, 1.0), Vector2(Kind.PLANK, -1.0)]
	_wood.quad(p, [Vector2(u.x, v.x), Vector2(u.y, v.x), Vector2(u.y, v.y), Vector2(u.x, v.y)], ends, [lit, lit, lit, lit], plank.up)
	if _far:
		return
	for k: int in 4:
		var l: int = (k + 1) % 4
		_wood.quad([p[k], p[l], p[l] + down, p[k] + down], [Vector2(u.x, v.x), Vector2(u.y, v.x), Vector2(u.y, v.x + 0.008), Vector2(u.x, v.x + 0.008)], [ends[k], ends[l], ends[l], ends[k]], [dark, dark, dark, dark], (p[k] + p[l]) * 0.5 - top)

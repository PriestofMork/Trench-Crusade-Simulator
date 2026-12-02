class_name GroundMesh
extends RefCounted
## The shaped ground (brief 021) as meshes, one per square of CHUNK cells so
## the editor rebuilds only what changed. The triangles are the ones the rules
## use (Ground.cell_triangles()), with the walls' faces and, at the table's
## edge, a side down to below the lowest ground.

const CHUNK: int = 24
const SIDE_DEPTH: float = 1.0
## How a line lies above the ground it follows, inches.
const LIFT: float = 0.06


static func chunks_x(ground: Ground) -> int:
	return ceili(float(ground.cells_x) / CHUNK)


static func chunks_z(ground: Ground) -> int:
	return ceili(float(ground.cells_z) / CHUNK)


## The mesh of chunk (cx, cz). `colour`, if given, is asked for the colour of
## each triangle (its three corners, and whether it is part of a wall).
static func chunk(ground: Ground, cx: int, cz: int, side_bottom: float, colour: Callable = Callable()) -> ArrayMesh:
	var tops: PackedVector3Array = PackedVector3Array()
	var faces: PackedVector3Array = PackedVector3Array()
	for iz: int in range(cz * CHUNK, mini((cz + 1) * CHUNK, ground.cells_z)):
		for ix: int in range(cx * CHUNK, mini((cx + 1) * CHUNK, ground.cells_x)):
			ground.cell_triangles(ix, iz, tops, faces)
			if colour.is_null():
				_add_sides(ground, ix, iz, side_bottom, faces)
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for k: int in range(0, tops.size(), 3):
		_add_triangle(st, tops[k], tops[k + 1], tops[k + 2], colour, false)
	st.set_smooth_group(1)
	for k: int in range(0, faces.size(), 4):
		_add_triangle(st, faces[k], faces[k + 1], faces[k + 2], colour, true)
		_add_triangle(st, faces[k], faces[k + 2], faces[k + 3], colour, true)
	st.generate_normals()
	return st.commit()


static func _add_triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, colour: Callable, wall: bool) -> void:
	if (b - a).cross(c - a).length_squared() < 1e-12:
		return
	if not colour.is_null():
		st.set_color(colour.call(a, b, c, wall))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## The table's side below a cell at its edge.
static func _add_sides(ground: Ground, ix: int, iz: int, bottom: float, faces: PackedVector3Array) -> void:
	if ix > 0 and iz > 0 and ix < ground.cells_x - 1 and iz < ground.cells_z - 1:
		return
	var tops: PackedVector3Array = PackedVector3Array()
	ground.cell_triangles(ix, iz, tops, PackedVector3Array())
	var far: Vector2 = Vector2(ground.cells_x, ground.cells_z) * Ground.CELL
	for k: int in range(0, tops.size(), 3):
		for j: int in 3:
			var a: Vector3 = tops[k + j]
			var b: Vector3 = tops[k + (j + 1) % 3]
			var edge: bool = (
				(a.x < 1e-5 and b.x < 1e-5) or (a.z < 1e-5 and b.z < 1e-5)
				or (a.x > far.x - 1e-5 and b.x > far.x - 1e-5) or (a.z > far.y - 1e-5 and b.z > far.y - 1e-5)
			)
			if edge:
				faces.append_array([b, a, Vector3(a.x, bottom, a.z), Vector3(b.x, bottom, b.z)])


## A flat point a line is drawn through, put just above the ground there.
static func over(ground: Ground, p: Vector3, lift: float = LIFT) -> Vector3:
	return Vector3(p.x, ground.height_at(Vector2(p.x, p.z)) + lift, p.z)


## Whether something drawn round `at` lies on the ground (not on a piece).
static func lies_on(ground: Ground, at: Vector3) -> bool:
	return ground != null and absf(ground.height_at(Vector2(at.x, at.z)) - at.y) < 0.2

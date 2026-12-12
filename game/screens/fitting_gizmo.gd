class_name FittingGizmo
extends MeshInstance3D
## Briefs 020b and 020c: the fitting room's overlay: lines for the marks
## (points, poles, front and up arrows, gaps) and small squares for the
## handles that can be dragged (a pole's end, an arrow's tip). Drawn on top
## of everything. Handles are picked by distance on screen.
## Brief 020e: the transform tool on the picked handle, as Blender's: three
## axis arrows to move along and three rings to turn about (X red, Y green,
## Z blue), picked and dragged with the mouse; a white ring round them,
## facing the camera, to turn about the line of sight; where scaling is
## allowed, a white square in the middle to scale by.

const PICK_PIXELS: float = 10.0
## A handle's half size as a share of the camera's distance.
const HANDLE_SHARE: float = 0.008
const HOVER_COLOUR: Color = Color(1.0, 0.95, 0.4)

## The handles: {"id": String, "at": Vector3 (world), "colour": Color}.
var handles: Array[Dictionary] = []
var hover: String = ""

## The transform tool: shown when `tool_parts` is not 0.
const MOVE: int = 1
const TURN: int = 2
const SCALE: int = 4
const VIEW_COLOUR: Color = Color(0.9, 0.9, 0.9)
## The tool's size as a share of the camera's distance.
const TOOL_SHARE: float = 0.12
const RING_SEGMENTS: int = 48
const AXIS_COLOURS: Array[Color] = [Color(0.95, 0.3, 0.3), Color(0.45, 0.9, 0.35), Color(0.35, 0.55, 1.0)]
var tool_at: Vector3 = Vector3.ZERO
var tool_basis: Basis = Basis.IDENTITY
var tool_parts: int = 0
## The part under the mouse or held: "move0".."move2", "turn0".."turn2",
## "view" (the camera-facing ring), "scale", or "".
var tool_hover: String = ""
## When set, the tool shows only this part (a twist: one ring).
var tool_only: String = ""

var _lines: Array[Array] = []
var _mesh: ImmediateMesh = ImmediateMesh.new()


func _ready() -> void:
	mesh = _mesh
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	material.render_priority = 10
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func clear() -> void:
	_lines.clear()
	handles.clear()


## A line from `a` to `b`, world space.
func line(a: Vector3, b: Vector3, colour: Color) -> void:
	_lines.append([a, b, colour])


## An arrow from `a` to `b`, with a small head.
func arrow(a: Vector3, b: Vector3, colour: Color, camera: Camera3D) -> void:
	line(a, b, colour)
	var d: Vector3 = b - a
	if d.length() < 0.0001:
		return
	var side: Vector3 = d.cross(camera.global_basis.z).normalized() * d.length() * 0.12
	line(b, b - d * 0.25 + side, colour)
	line(b, b - d * 0.25 - side, colour)


## A small cross at `at` (a point mark).
func cross(at: Vector3, colour: Color, camera: Camera3D) -> void:
	var s: float = camera.global_position.distance_to(at) * HANDLE_SHARE * 1.5
	for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		line(at - axis * s, at + axis * s, colour)


## A handle; `diamond`: drawn as a diamond (a marker), else a square.
func handle(id: String, at: Vector3, colour: Color, diamond: bool = false) -> void:
	handles.append({"id": id, "at": at, "colour": colour, "diamond": diamond})


## The tool's parts as screen-space polylines: part name to points (world).
func _tool_shapes(camera: Camera3D) -> Dictionary[String, PackedVector3Array]:
	var shapes: Dictionary[String, PackedVector3Array] = {}
	if tool_parts == 0:
		return shapes
	var size: float = camera.global_position.distance_to(tool_at) * TOOL_SHARE
	for i: int in 3:
		var axis: Vector3 = tool_basis[i].normalized()
		if tool_parts & MOVE:
			shapes["move%d" % i] = PackedVector3Array([tool_at + axis * size * 0.2, tool_at + axis * size])
		if tool_parts & TURN:
			var u: Vector3 = tool_basis[(i + 1) % 3].normalized()
			var v: Vector3 = axis.cross(u).normalized()
			var ring: PackedVector3Array = PackedVector3Array()
			for k: int in RING_SEGMENTS + 1:
				var a: float = TAU * k / RING_SEGMENTS
				ring.append(tool_at + (u * cos(a) + v * sin(a)) * size * 0.8)
			shapes["turn%d" % i] = ring
	var right: Vector3 = camera.global_basis.x
	var up: Vector3 = camera.global_basis.y
	if tool_parts & TURN:
		var view: PackedVector3Array = PackedVector3Array()
		for k: int in RING_SEGMENTS + 1:
			var a: float = TAU * k / RING_SEGMENTS
			view.append(tool_at + (right * cos(a) + up * sin(a)) * size * 1.0)
		shapes["view"] = view
	if tool_parts & SCALE:
		var h: float = size * 0.22
		shapes["scale"] = PackedVector3Array([
			tool_at + (right + up) * h, tool_at + (right - up) * h, tool_at + (-right - up) * h,
			tool_at + (-right + up) * h, tool_at + (right + up) * h])
	if tool_only != "":
		var only: Dictionary[String, PackedVector3Array] = {}
		if shapes.has(tool_only):
			only[tool_only] = shapes[tool_only]
		return only
	return shapes


func _part_colour(part: String) -> Color:
	if part == tool_hover:
		return HOVER_COLOUR
	if part == "view" or part == "scale":
		return VIEW_COLOUR
	return AXIS_COLOURS[int(part.right(1))]


## The tool part under `mouse`, or "".
func pick_tool(camera: Camera3D, mouse: Vector2) -> String:
	var best: String = ""
	var best_distance: float = PICK_PIXELS
	var shapes: Dictionary[String, PackedVector3Array] = _tool_shapes(camera)
	for part: String in shapes:
		var points: PackedVector3Array = shapes[part]
		for k: int in points.size() - 1:
			if camera.is_position_behind(points[k]) or camera.is_position_behind(points[k + 1]):
				continue
			var a: Vector2 = camera.unproject_position(points[k])
			var b: Vector2 = camera.unproject_position(points[k + 1])
			var distance: float = mouse.distance_to(Geometry2D.get_closest_point_to_segment(mouse, a, b))
			if distance < best_distance:
				best_distance = distance
				best = part
	return best


## The axis (world) of a tool part.
func tool_axis(part: String) -> Vector3:
	return tool_basis[int(part.right(1))].normalized()


## Redraws for `camera`.
func draw(camera: Camera3D) -> void:
	_mesh.clear_surfaces()
	var all: Array[Array] = _lines.duplicate()
	var shapes: Dictionary[String, PackedVector3Array] = _tool_shapes(camera)
	for part: String in shapes:
		var colour: Color = _part_colour(part)
		var points: PackedVector3Array = shapes[part]
		for k: int in points.size() - 1:
			all.append([points[k], points[k + 1], colour])
		if part.begins_with("move"):
			var tip: Vector3 = points[1]
			var d: Vector3 = points[1] - points[0]
			var side: Vector3 = d.cross(camera.global_basis.z).normalized() * d.length() * 0.08
			all.append([tip, tip - d * 0.18 + side, colour])
			all.append([tip, tip - d * 0.18 - side, colour])
	for entry: Dictionary in handles:
		var at: Vector3 = entry["at"]
		var colour: Color = HOVER_COLOUR if entry["id"] == hover else entry["colour"]
		var s: float = camera.global_position.distance_to(at) * HANDLE_SHARE
		var u: Vector3 = camera.global_basis.x * s
		var v: Vector3 = camera.global_basis.y * s
		if entry.get("diamond", false):
			var tips: Array[Vector3] = [at + u * 1.5, at + v * 1.5, at - u * 1.5, at - v * 1.5]
			for k: int in 4:
				all.append([tips[k], tips[(k + 1) % 4], colour])
			all.append([at + u * 0.4, at - u * 0.4, colour])
			continue
		var corners: Array[Vector3] = [at + u + v, at + u - v, at - u - v, at - u + v]
		for k: int in 4:
			all.append([corners[k], corners[(k + 1) % 4], colour])
		all.append([corners[0], corners[2], colour])
		all.append([corners[1], corners[3], colour])
	if all.is_empty():
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for entry: Array in all:
		_mesh.surface_set_color(entry[2])
		_mesh.surface_add_vertex(entry[0])
		_mesh.surface_set_color(entry[2])
		_mesh.surface_add_vertex(entry[1])
	_mesh.surface_end()


## The handle under `mouse`, or "".
func pick(camera: Camera3D, mouse: Vector2) -> String:
	var best: String = ""
	var best_distance: float = PICK_PIXELS
	for entry: Dictionary in handles:
		var at: Vector3 = entry["at"]
		if camera.is_position_behind(at):
			continue
		var distance: float = camera.unproject_position(at).distance_to(mouse)
		if distance < best_distance:
			best_distance = distance
			best = entry["id"]
	return best


## Every handle near `mouse`, nearest first.
func pick_all(camera: Camera3D, mouse: Vector2) -> Array[String]:
	var near: Array[Array] = []
	for entry: Dictionary in handles:
		var at: Vector3 = entry["at"]
		if camera.is_position_behind(at):
			continue
		var distance: float = camera.unproject_position(at).distance_to(mouse)
		if distance < PICK_PIXELS:
			near.append([distance, entry["id"]])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var result: Array[String] = []
	for entry: Array in near:
		result.append(entry[1])
	return result


## Where the mouse is on the plane through `through` facing the camera.
static func on_plane(camera: Camera3D, mouse: Vector2, through: Vector3) -> Vector3:
	var plane: Plane = Plane(camera.global_basis.z, through)
	var hit: Variant = plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit is Vector3 else through

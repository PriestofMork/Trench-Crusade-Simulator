class_name FittingGizmo
extends MeshInstance3D
## Briefs 020b and 020c: the fitting room's overlay: lines for the marks
## (points, poles, front and up arrows, gaps) and small squares for the
## handles that can be dragged (a pole's end, an arrow's tip). Drawn on top
## of everything. Handles are picked by distance on screen.

const PICK_PIXELS: float = 10.0
## A handle's half size as a share of the camera's distance.
const HANDLE_SHARE: float = 0.008
const HOVER_COLOUR: Color = Color(1.0, 0.95, 0.4)

## The handles: {"id": String, "at": Vector3 (world), "colour": Color}.
var handles: Array[Dictionary] = []
var hover: String = ""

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


func handle(id: String, at: Vector3, colour: Color) -> void:
	handles.append({"id": id, "at": at, "colour": colour})


## Redraws for `camera`.
func draw(camera: Camera3D) -> void:
	_mesh.clear_surfaces()
	var all: Array[Array] = _lines.duplicate()
	for entry: Dictionary in handles:
		var at: Vector3 = entry["at"]
		var colour: Color = HOVER_COLOUR if entry["id"] == hover else entry["colour"]
		var s: float = camera.global_position.distance_to(at) * HANDLE_SHARE
		var u: Vector3 = camera.global_basis.x * s
		var v: Vector3 = camera.global_basis.y * s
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


## Where the mouse is on the plane through `through` facing the camera.
static func on_plane(camera: Camera3D, mouse: Vector2, through: Vector3) -> Vector3:
	var plane: Plane = Plane(camera.global_basis.z, through)
	var hit: Variant = plane.intersects_ray(camera.project_ray_origin(mouse), camera.project_ray_normal(mouse))
	return hit if hit is Vector3 else through

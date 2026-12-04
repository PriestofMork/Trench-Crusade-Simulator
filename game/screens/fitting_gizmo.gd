class_name FittingGizmo
extends MeshInstance3D
## Brief 020b: the fitting room's on-screen handles around the picked item:
## three arrows (move), three rings (rotate) or three bars with a box at the
## end (scale, the same on every axis). Drawn on top of everything, the same
## size on screen whatever the zoom. Picked by distance on screen.

enum Mode { MOVE, ROTATE, SCALE }

const COLOURS: Array[Color] = [Color(0.95, 0.3, 0.3), Color(0.4, 0.9, 0.35), Color(0.35, 0.55, 1.0)]
const HOVER_COLOUR: Color = Color(1.0, 0.9, 0.3)
## Handle length as a share of the camera's distance.
const SCREEN_SHARE: float = 0.18
const PICK_PIXELS: float = 10.0
const RING_SEGMENTS: int = 48

var mode: Mode = Mode.MOVE
## The item's frame in world space (the handles' origin and axes).
var frame: Transform3D = Transform3D.IDENTITY
var hover_axis: int = -1
## The length of a handle in world units (set by update_for()).
var length: float = 1.0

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


## The axes of the handles, world space, unit length.
func axes() -> Array[Vector3]:
	var b: Basis = frame.basis.orthonormalized()
	return [b.x, b.y, b.z]


## Redraws at `frame` for `camera`.
func update_for(camera: Camera3D) -> void:
	length = camera.global_position.distance_to(frame.origin) * SCREEN_SHARE
	_mesh.clear_surfaces()
	if not visible:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	for axis: int in 3:
		var colour: Color = HOVER_COLOUR if axis == hover_axis else COLOURS[axis]
		for segment: Array in _segments(axis):
			_mesh.surface_set_color(colour)
			_mesh.surface_add_vertex(segment[0])
			_mesh.surface_set_color(colour)
			_mesh.surface_add_vertex(segment[1])
	_mesh.surface_end()


## The handle of `axis` as line segments, world space.
func _segments(axis: int) -> Array:
	var o: Vector3 = frame.origin
	var a: Array[Vector3] = axes()
	var d: Vector3 = a[axis]
	var u: Vector3 = a[(axis + 1) % 3]
	var v: Vector3 = a[(axis + 2) % 3]
	var result: Array = []
	match mode:
		Mode.MOVE:
			var tip: Vector3 = o + d * length
			result.append([o, tip])
			for side: Vector3 in [u, -u, v, -v]:
				result.append([tip, tip - d * length * 0.15 + side * length * 0.06])
		Mode.ROTATE:
			var radius: float = length * 0.8
			for k: int in RING_SEGMENTS:
				var a0: float = TAU * k / RING_SEGMENTS
				var a1: float = TAU * (k + 1) / RING_SEGMENTS
				result.append([o + (u * cos(a0) + v * sin(a0)) * radius, o + (u * cos(a1) + v * sin(a1)) * radius])
		Mode.SCALE:
			var end: Vector3 = o + d * length
			result.append([o, end])
			var s: float = length * 0.06
			var corners: Array[Vector3] = [end + (u + v) * s, end + (u - v) * s, end + (-u - v) * s, end + (-u + v) * s]
			for k: int in 4:
				result.append([corners[k], corners[(k + 1) % 4]])
	return result


## The axis whose handle is under `mouse` (within PICK_PIXELS), or -1.
func pick(camera: Camera3D, mouse: Vector2) -> int:
	if not visible:
		return -1
	var best: int = -1
	var best_distance: float = PICK_PIXELS
	for axis: int in 3:
		for segment: Array in _segments(axis):
			var a: Vector3 = segment[0]
			var b: Vector3 = segment[1]
			if camera.is_position_behind(a) or camera.is_position_behind(b):
				continue
			var p: Vector2 = Geometry2D.get_closest_point_to_segment(mouse, camera.unproject_position(a), camera.unproject_position(b))
			if p.distance_to(mouse) < best_distance:
				best_distance = p.distance_to(mouse)
				best = axis
	return best


## Where a drag that began at `start` (mouse) with the item at `begin`
## (world) and is now at `mouse` puts the item, on `axis`.
func dragged(camera: Camera3D, begin: Transform3D, axis: int, start: Vector2, mouse: Vector2) -> Transform3D:
	var d: Vector3 = axes()[axis]
	var o: Vector3 = begin.origin
	match mode:
		Mode.MOVE:
			var screen: Vector2 = camera.unproject_position(o + d * length) - camera.unproject_position(o)
			if screen.length() < 1.0:
				return begin
			var along: float = (mouse - start).dot(screen.normalized()) / screen.length() * length
			return Transform3D(begin.basis, o + d * along)
		Mode.ROTATE:
			var centre: Vector2 = camera.unproject_position(o)
			var angle: float = (start - centre).angle_to(mouse - centre)
			# Screen angles turn clockwise; the axis pointing at the camera turns the other way.
			var towards: float = d.dot(camera.global_position - o)
			var turn: float = -angle if towards > 0.0 else angle
			return Transform3D(Basis(d, turn) * begin.basis, o)
		Mode.SCALE:
			var factor: float = exp(((mouse.x - start.x) - (mouse.y - start.y)) * 0.006)
			var b: Basis = begin.basis
			return Transform3D(Basis(b.x * factor, b.y * factor, b.z * factor), o)
	return begin

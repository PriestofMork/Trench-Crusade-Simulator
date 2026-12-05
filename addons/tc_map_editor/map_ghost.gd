@tool
class_name MapGhost
extends Node3D
## The see-through preview of a line or ramp being drawn (brief 021c): a tint
## over the ground it lays, its middle line, the handles of a ramp's ends, and
## the numbers beside it. Editor only; the ground under it is already laid for
## real, so this only marks it as not finished yet.

## How far above the ground the tint and lines are drawn, inches.
const LIFT: float = 0.06
const HANDLE_RADIUS: float = 0.4

var _strip: MeshInstance3D
var _lines: MeshInstance3D
var _labels: Array[Label3D] = []


func _init() -> void:
	_strip = _mesh_node(true)
	_lines = _mesh_node(false)


func _mesh_node(fill: bool) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = ImmediateMesh.new()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.no_depth_test = true
	if fill:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


## A strip `half` wide each side along `path`, tinted, with its middle line,
## the corners in `corners` marked, and a handle ring round each of `handles`.
func show_path(root: MapRoot, path: PackedVector2Array, half: float, tint: Color, corners: PackedVector2Array, handles: PackedVector2Array) -> void:
	var fill: ImmediateMesh = _strip.mesh as ImmediateMesh
	var lines: ImmediateMesh = _lines.mesh as ImmediateMesh
	fill.clear_surfaces()
	lines.clear_surfaces()
	var dense: PackedVector2Array = _dense(path)
	var solid: Color = Color(tint, 1.0)
	if dense.size() >= 2:
		fill.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in dense.size() - 1:
			var a: Vector2 = dense[k]
			var b: Vector2 = dense[k + 1]
			var na: Vector2 = _side(dense, k) * half
			var nb: Vector2 = _side(dense, k + 1) * half
			var quad: Array[Vector2] = [a + na, b + nb, b - nb, a - na]
			for i: int in [0, 1, 2, 0, 2, 3]:
				fill.surface_set_color(tint)
				fill.surface_add_vertex(_on(root, quad[i]))
		fill.surface_end()
		lines.surface_begin(Mesh.PRIMITIVE_LINES)
		for k: int in dense.size() - 1:
			_segment(lines, root, dense[k], dense[k + 1], solid)
		lines.surface_end()
	if not corners.is_empty() or not handles.is_empty():
		lines.surface_begin(Mesh.PRIMITIVE_LINES)
		for c: Vector2 in corners:
			_segment(lines, root, c + Vector2(-0.25, -0.25), c + Vector2(0.25, 0.25), solid)
			_segment(lines, root, c + Vector2(-0.25, 0.25), c + Vector2(0.25, -0.25), solid)
		for h: Vector2 in handles:
			for k: int in 24:
				_segment(lines, root, h + Vector2.from_angle(TAU * k / 24.0) * HANDLE_RADIUS, h + Vector2.from_angle(TAU * (k + 1) / 24.0) * HANDLE_RADIUS, Color.WHITE)
		lines.surface_end()


## Numbers beside the line: [where (Vector3, table space), text, colour] each.
func show_labels(items: Array) -> void:
	while _labels.size() < items.size():
		var label: Label3D = Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.fixed_size = true
		label.pixel_size = 0.0012
		label.font_size = 28
		label.outline_size = 8
		label.render_priority = 2
		label.outline_render_priority = 1
		add_child(label)
		_labels.append(label)
	for k: int in _labels.size():
		_labels[k].visible = k < items.size()
		if k < items.size():
			_labels[k].position = items[k][0]
			_labels[k].text = items[k][1]
			_labels[k].modulate = items[k][2]


func _segment(mesh: ImmediateMesh, root: MapRoot, a: Vector2, b: Vector2, colour: Color) -> void:
	mesh.surface_set_color(colour)
	mesh.surface_add_vertex(_on(root, a))
	mesh.surface_set_color(colour)
	mesh.surface_add_vertex(_on(root, b))


static func _on(root: MapRoot, p: Vector2) -> Vector3:
	return Vector3(p.x, root.ground_height(p) + LIFT, p.y)


## The path with a point at least every 0.4", so the tint follows the ground.
static func _dense(path: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in path.size():
		if k > 0:
			var steps: int = ceili(path[k - 1].distance_to(path[k]) / 0.4)
			for s: int in range(1, steps):
				out.append(path[k - 1].lerp(path[k], float(s) / steps))
		out.append(path[k])
	return out


## The unit way to the left of the path at point k.
static func _side(path: PackedVector2Array, k: int) -> Vector2:
	var way: Vector2 = path[mini(k + 1, path.size() - 1)] - path[maxi(k - 1, 0)]
	if way.length() < 0.0001:
		return Vector2.ZERO
	return way.normalized().orthogonal()

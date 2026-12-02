@tool
extends EditorPlugin
## The map editor plugin (brief 016): adds the "TC Map" dock. The node types
## (MapRoot, KitInstance, BlockBox, BlockRamp) are global classes, so they
## appear in Add Child Node on their own. While a MapRoot is selected and a
## ground brush is picked, the left mouse button paints the ground in the 3D
## view (brief 021); each stroke is one step of Godot's undo.

const RING_COLOUR: Color = Color(1.0, 0.9, 0.3)
const RING_LIFT: float = 0.08

var _dock: Control
var _root: MapRoot = null
var _ring: MeshInstance3D = null
## Where the mouse is on the ground; x is INF when it is not on it.
var _at: Vector3 = Vector3(INF, INF, INF)
var _painting: bool = false
var _shift: bool = false


func _enter_tree() -> void:
	_dock = preload("res://addons/tc_map_editor/map_dock.gd").new()
	add_control_to_dock(DOCK_SLOT_RIGHT_UL, _dock)


func _exit_tree() -> void:
	_let_go()
	if _dock != null:
		remove_control_from_docks(_dock)
		_dock.queue_free()
		_dock = null


func _handles(object: Object) -> bool:
	return object is MapRoot


func _edit(object: Object) -> void:
	if object != _root:
		_let_go()
		_root = object as MapRoot


func _make_visible(visible: bool) -> void:
	if not visible:
		_let_go()


func _brush() -> GroundSheet.Brush:
	return int(TcMapSettings.painting[&"brush"]) as GroundSheet.Brush


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not is_instance_valid(_root) or not _root.is_inside_tree() or not event is InputEventMouse:
		return AFTER_GUI_INPUT_PASS
	if _brush() == GroundSheet.Brush.NONE and not _painting:
		_hide_ring()
		return AFTER_GUI_INPUT_PASS
	_shift = (event as InputEventMouse).shift_pressed
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index != MOUSE_BUTTON_LEFT:
		return AFTER_GUI_INPUT_PASS
	_find(camera, (event as InputEventMouse).position)
	if button != null:
		if not button.pressed and not _painting:
			return AFTER_GUI_INPUT_PASS
		if button.pressed and _at.x < INF:
			_begin()
		elif not button.pressed:
			_finish()
		return AFTER_GUI_INPUT_STOP
	if _painting:
		if _at.x < INF:
			_root.draw_cells(_root.sheet.drag_to(Vector2(_at.x, _at.z)))
		_draw_ring()
		return AFTER_GUI_INPUT_STOP
	_draw_ring()
	return AFTER_GUI_INPUT_PASS


## The point of the ground under the mouse.
func _find(camera: Camera3D, mouse: Vector2) -> void:
	var to_map: Transform3D = _root.global_transform.affine_inverse()
	var origin: Vector3 = to_map * camera.project_ray_origin(mouse)
	var direction: Vector3 = (to_map.basis * camera.project_ray_normal(mouse)).normalized()
	_at = Vector3(INF, INF, INF)
	if _root.sheet != null:
		_at = _root.sheet.ray_point(origin, direction)
	elif direction.y < -0.001:
		var p: Vector3 = origin - direction * (origin.y / direction.y)
		if Rect2(0.0, 0.0, _root.table_width, _root.table_depth).has_point(Vector2(p.x, p.z)):
			_at = p


func _begin() -> void:
	var sheet: GroundSheet = _root.sheet_to_paint()
	if sheet == null:
		return
	for key: StringName in TcMapSettings.painting:
		sheet.set(key, TcMapSettings.painting[key])
	_painting = true
	_root.draw_cells(sheet.begin(Vector2(_at.x, _at.z)))


## The land brushes go on working while the button is held still.
func _process(delta: float) -> void:
	if not _painting:
		return
	if not is_instance_valid(_root) or not _root.is_inside_tree():
		_painting = false
		return
	if _at.x < INF:
		var cells: Rect2i = _root.sheet.dab(Vector2(_at.x, _at.z), minf(delta, 0.1), _shift)
		if cells.has_area():
			_root.draw_cells(cells)
			_draw_ring()


func _finish() -> void:
	if not _painting:
		return
	_painting = false
	var patch: GroundSheet.Patch = _root.sheet.end()
	if patch == null:
		return
	_root.draw_cells(patch.cells)
	_root.stroke_done(patch.cells)
	var undo: EditorUndoRedoManager = get_undo_redo()
	undo.create_action("Ground: %s" % GroundSheet.BRUSH_NAMES[_root.sheet.brush], UndoRedo.MERGE_DISABLE, _root)
	undo.add_do_method(_root, &"put_patch", patch, 1)
	undo.add_undo_method(_root, &"put_patch", patch, 0)
	undo.commit_action(false)


func _let_go() -> void:
	if _painting and is_instance_valid(_root):
		_finish()
	_painting = false
	_hide_ring()
	_root = null


func _hide_ring() -> void:
	if is_instance_valid(_ring):
		_ring.queue_free()
	_ring = null


func _draw_ring() -> void:
	if _at.x == INF:
		_hide_ring()
		return
	if not is_instance_valid(_ring):
		_ring = MeshInstance3D.new()
		_ring.mesh = ImmediateMesh.new()
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.albedo_color = RING_COLOUR
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.no_depth_test = true
		_ring.material_override = material
		_root.add_child(_ring, false, Node.INTERNAL_MODE_BACK)
	var mesh: ImmediateMesh = _ring.mesh as ImmediateMesh
	var radius: float = _radius()
	mesh.clear_surfaces()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for k: int in 65:
		var p: Vector2 = Vector2(_at.x, _at.z) + Vector2.from_angle(TAU * k / 64.0) * radius
		mesh.surface_add_vertex(Vector3(p.x, _root.ground_height(p) + RING_LIFT, p.y))
	mesh.surface_end()


func _radius() -> float:
	var settings: Dictionary[StringName, Variant] = TcMapSettings.painting
	match _brush():
		GroundSheet.Brush.TRENCH, GroundSheet.Brush.RAMP:
			return float(settings[&"trench_width"]) / 2.0
		GroundSheet.Brush.MOUND:
			return float(settings[&"mound_width"]) / 2.0
	return float(settings[&"radius"])

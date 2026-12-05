@tool
extends EditorPlugin
## The map editor plugin (brief 016): adds the "TC Map" dock. The node types
## (MapRoot, KitInstance, BlockBox, BlockRamp) are global classes, so they
## appear in Add Child Node on their own. While a MapRoot is selected and a
## ground brush is picked, the left mouse button paints the ground in the 3D
## view (brief 021); each stroke is one step of Godot's undo.
##
## Lines and ramps (brief 021c): in Line mode each click adds a corner and the
## line is laid for real under a see-through tint as the mouse moves; Enter, a
## double click or clicking the last corner again finishes it as one undo step,
## Backspace takes back a corner and Escape puts everything back. A ramp is
## click (foot), click (top), then its ends can be dragged until Enter or the
## dock's Make ramp. Snapping is on unless Alt is held; Shift snaps to 90°.

const RING_COLOUR: Color = Color(1.0, 0.9, 0.3)
const RING_LIFT: float = 0.08
const LINE_TINT: Color = Color(1.0, 0.85, 0.3, 0.22)
const BAD_TINT: Color = Color(1.0, 0.2, 0.15, 0.32)
const TEXT_COLOUR: Color = Color(1.0, 0.95, 0.75)
const BAD_TEXT: Color = Color(1.0, 0.45, 0.4)
## Clicking this near the last corner finishes a line, inches.
const SAME_CORNER: float = 0.3
## A ramp's end can be picked up this near its handle, inches.
const HANDLE_REACH: float = 0.75

enum RampStep { NONE, PLACING, ADJUSTING }

var _dock: Control
var _root: MapRoot = null
var _ring: MeshInstance3D = null
## Where the mouse is on the ground; x is INF when it is not on it.
var _at: Vector3 = Vector3(INF, INF, INF)
var _painting: bool = false
var _shift: bool = false
var _alt: bool = false
## The brush the line or ramp being placed was started with.
var _tool_brush: GroundSheet.Brush = GroundSheet.Brush.NONE
## A line: its corners, the snapped point the mouse is at, and the way its
## turns snap from (radians; along the trench it started on, if any).
var _line: PackedVector2Array = PackedVector2Array()
var _line_end: Vector2 = Vector2.ZERO
var _line_reference: float = 0.0
## A ramp: where its foot and top were put (before snapping), its plan, and
## the end being dragged (0 foot, 1 top, -1 none).
var _ramp_step: RampStep = RampStep.NONE
var _foot: Vector2 = Vector2.ZERO
var _top: Vector2 = Vector2.ZERO
var _plan: Dictionary = {}
var _handle: int = -1
var _ghost: MapGhost = null


func _enter_tree() -> void:
	_dock = preload("res://addons/tc_map_editor/map_dock.gd").new()
	_dock.connect(&"make_ramp", _make_ramp)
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


func _line_mode(brush: GroundSheet.Brush) -> bool:
	return bool(TcMapSettings.painting[&"line"]) and GroundSheet.LINE_BRUSHES.has(brush)


## A line or ramp is being placed.
func _placing() -> bool:
	return not _line.is_empty() or _ramp_step != RampStep.NONE


## 0: no snapping (Alt), 2: 90° steps (Shift), 1: 15° steps.
func _snap_mode() -> int:
	if _alt:
		return 0
	return 2 if _shift else 1


func _forward_3d_gui_input(camera: Camera3D, event: InputEvent) -> int:
	if not is_instance_valid(_root) or not _root.is_inside_tree():
		return AFTER_GUI_INPUT_PASS
	if _placing() and _brush() != _tool_brush:
		_cancel_placing()
	if event is InputEventKey:
		return _key(event as InputEventKey)
	if not event is InputEventMouse:
		return AFTER_GUI_INPUT_PASS
	var brush: GroundSheet.Brush = _brush()
	if brush == GroundSheet.Brush.NONE and not _painting:
		_hide_ring()
		return AFTER_GUI_INPUT_PASS
	_shift = (event as InputEventMouse).shift_pressed
	_alt = (event as InputEventMouse).alt_pressed
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.button_index != MOUSE_BUTTON_LEFT:
		return AFTER_GUI_INPUT_PASS
	_find(camera, (event as InputEventMouse).position)
	if brush == GroundSheet.Brush.RAMP:
		return _ramp_input(button)
	if _line_mode(brush):
		return _line_input(button)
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


func _key(key: InputEventKey) -> int:
	if not key.pressed or not _placing():
		return AFTER_GUI_INPUT_PASS
	match key.keycode:
		KEY_ESCAPE:
			_cancel_placing()
		KEY_BACKSPACE:
			if _line.is_empty():
				return AFTER_GUI_INPUT_STOP
			_line.remove_at(_line.size() - 1)
			if _line.is_empty():
				_cancel_placing()
			else:
				_preview_line()
		KEY_ENTER, KEY_KP_ENTER:
			if not _line.is_empty():
				_finish_line()
			else:
				_make_ramp()
		_:
			return AFTER_GUI_INPUT_PASS
	return AFTER_GUI_INPUT_STOP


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


## The sheet with the dock's settings, made now if the table was flat.
func _sheet() -> GroundSheet:
	var sheet: GroundSheet = _root.sheet_to_paint()
	if sheet != null:
		for key: StringName in TcMapSettings.painting:
			sheet.set(key, TcMapSettings.painting[key])
	return sheet


func _begin() -> void:
	var sheet: GroundSheet = _sheet()
	if sheet == null:
		return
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
	_commit(GroundSheet.BRUSH_NAMES[_root.sheet.brush])


## Ends the stroke, line or ramp as one step of the editor's undo.
func _commit(action: String) -> void:
	var patch: GroundSheet.Patch = _root.sheet.end()
	if patch == null:
		return
	_root.draw_cells(patch.cells)
	_root.stroke_done(patch.cells)
	var undo: EditorUndoRedoManager = get_undo_redo()
	undo.create_action("Ground: %s" % action, UndoRedo.MERGE_DISABLE, _root)
	undo.add_do_method(_root, &"put_patch", patch, 1)
	undo.add_undo_method(_root, &"put_patch", patch, 0)
	undo.commit_action(false)


func _let_go() -> void:
	if _painting and is_instance_valid(_root):
		_finish()
	_painting = false
	if _placing() and is_instance_valid(_root):
		_cancel_placing()
	_line.clear()
	_ramp_step = RampStep.NONE
	_hide_ring()
	_hide_ghost()
	_root = null


# --- Lines -------------------------------------------------------------------


func _line_input(button: InputEventMouseButton) -> int:
	if _at.x == INF:
		return AFTER_GUI_INPUT_STOP if _placing() else AFTER_GUI_INPUT_PASS
	var p: Vector2 = Vector2(_at.x, _at.z)
	if button != null:
		if not button.pressed:
			return AFTER_GUI_INPUT_STOP if _placing() else AFTER_GUI_INPUT_PASS
		if _line.is_empty():
			_start_line(p)
		elif button.double_click or _line_end.distance_to(_line[_line.size() - 1]) < SAME_CORNER:
			_finish_line()
		else:
			_line.append(_line_end)
			_preview_line()
		return AFTER_GUI_INPUT_STOP
	if _line.is_empty():
		_draw_ring()
		return AFTER_GUI_INPUT_PASS
	_line_end = _root.sheet.snap_end(_line[_line.size() - 1], p, _line_reference, _snap_mode(), _brush() != GroundSheet.Brush.MOUND)
	_preview_line()
	return AFTER_GUI_INPUT_STOP


func _start_line(p: Vector2) -> void:
	var sheet: GroundSheet = _sheet()
	if sheet == null:
		return
	_hide_ring()
	_tool_brush = _brush()
	_line_reference = 0.0
	if _snap_mode() != 0 and _tool_brush != GroundSheet.Brush.MOUND:
		var middle: Dictionary = sheet.trench_middle(p)
		if not middle.is_empty():
			p = middle["at"]
			_line_reference = (middle["way"] as Vector2).angle()
	sheet.line_begin()
	_line = PackedVector2Array([p])
	_line_end = p
	_preview_line()


func _preview_line() -> void:
	var points: PackedVector2Array = _line.duplicate()
	points.append(_line_end)
	_root.draw_cells(_root.sheet.line_to(points))
	_draw_line_ghost(points)


func _finish_line() -> void:
	var sheet: GroundSheet = _root.sheet
	if _line.size() < 2:
		_cancel_placing()
		return
	# The mouse's part is dropped: the line ends at its last corner.
	var points: PackedVector2Array = _line.duplicate()
	points.append(_line[_line.size() - 1])
	_root.draw_cells(sheet.line_to(points))
	_line.clear()
	_hide_ghost()
	_commit("%s line" % GroundSheet.BRUSH_NAMES[sheet.brush])


func _draw_line_ghost(points: PackedVector2Array) -> void:
	var sheet: GroundSheet = _root.sheet
	var radius: float = float(TcMapSettings.painting[&"corner_radius"])
	var path: PackedVector2Array = GroundSheet.line_path(points, radius)
	_ghost_node().show_path(_root, path, sheet.reach(), LINE_TINT, _line, PackedVector2Array())
	var labels: Array = []
	var from: Vector2 = _line[_line.size() - 1]
	var length: float = from.distance_to(_line_end)
	if length > 0.05:
		var way: Vector2 = (_line_end - from) / length
		labels.append([_above((from + _line_end) * 0.5, 1.0), "%s\"  %d°" % [_inches(length), roundi(fposmod(rad_to_deg(-way.angle()), 360.0))], TEXT_COLOUR])
	var total: float = 0.0
	for k: int in path.size() - 1:
		total += path[k].distance_to(path[k + 1])
	var text: String = "total %s\"" % _inches(total)
	match sheet.brush:
		GroundSheet.Brush.TRENCH:
			text += "\n%s\" deep, %s walls" % [_inches(sheet.trench_depth), Ground.STYLE_NAMES[sheet.style]]
		GroundSheet.Brush.MOUND:
			text += "\n%s\" high" % _inches(sheet.mound_height)
	labels.append([_above(_line_end, 2.2), text, TEXT_COLOUR])
	_ghost_node().show_labels(labels)


# --- Ramps -------------------------------------------------------------------


func _ramp_input(button: InputEventMouseButton) -> int:
	if _at.x == INF:
		return AFTER_GUI_INPUT_STOP if _placing() else AFTER_GUI_INPUT_PASS
	var p: Vector2 = Vector2(_at.x, _at.z)
	if button != null:
		if not button.pressed:
			_handle = -1
			return AFTER_GUI_INPUT_STOP if _placing() else AFTER_GUI_INPUT_PASS
		match _ramp_step:
			RampStep.NONE:
				var sheet: GroundSheet = _sheet()
				if sheet == null:
					return AFTER_GUI_INPUT_STOP
				_hide_ring()
				_tool_brush = GroundSheet.Brush.RAMP
				sheet.ramp_begin()
				_foot = p
				_top = p
				_ramp_step = RampStep.PLACING
				_update_ramp(false)
			RampStep.PLACING:
				_top = p
				_ramp_step = RampStep.ADJUSTING
				_update_ramp(false)
			RampStep.ADJUSTING:
				_handle = -1
				if not _plan.is_empty():
					if p.distance_to(_plan["foot"]) < HANDLE_REACH:
						_handle = 0
					elif p.distance_to(_plan["top"]) < HANDLE_REACH:
						_handle = 1
		return AFTER_GUI_INPUT_STOP
	match _ramp_step:
		RampStep.PLACING:
			_top = p
			_update_ramp(false)
		RampStep.ADJUSTING:
			if _handle == 0:
				_foot = p
				_update_ramp(true)
			elif _handle == 1:
				_top = p
				_update_ramp(false)
		_:
			_draw_ring()
			return AFTER_GUI_INPUT_PASS
	return AFTER_GUI_INPUT_STOP


func _update_ramp(moving_foot: bool) -> void:
	var sheet: GroundSheet = _root.sheet
	_plan = sheet.ramp_plan(_foot, _top, _snap_mode(), moving_foot)
	_root.draw_cells(sheet.ramp_to(_plan))
	if _plan.is_empty():
		_ghost_node().show_path(_root, PackedVector2Array(), 0.0, LINE_TINT, PackedVector2Array([_foot]), PackedVector2Array())
		_ghost_node().show_labels([])
		return
	var foot: Vector2 = _plan["foot"]
	var top: Vector2 = _plan["top"]
	var problem: String = _plan["problem"]
	var handles: PackedVector2Array = PackedVector2Array([foot, top]) if _ramp_step == RampStep.ADJUSTING else PackedVector2Array()
	_ghost_node().show_path(_root, PackedVector2Array([foot, top]), sheet.reach(), BAD_TINT if problem != "" else LINE_TINT, PackedVector2Array(), handles)
	var labels: Array = [
		[_above(foot, 1.0), "foot %s\"" % _inches(_plan["low"]), TEXT_COLOUR],
		[_above(top, 1.0), "top %s\"" % _inches(_plan["high"]), TEXT_COLOUR],
		[_above((foot + top) * 0.5, 2.2), "%s\" long, %d°" % [_inches(_plan["length"]), roundi(_plan["slope"])], BAD_TEXT if problem != "" else TEXT_COLOUR],
	]
	if problem != "":
		labels.append([_above((foot + top) * 0.5, 3.2), problem, BAD_TEXT])
	_ghost_node().show_labels(labels)


## Makes the ramp being placed (Enter, or the dock's Make ramp).
func _make_ramp() -> void:
	if _ramp_step == RampStep.NONE or not is_instance_valid(_root):
		return
	if _plan.is_empty():
		_cancel_placing()
		return
	_ramp_step = RampStep.NONE
	_handle = -1
	_hide_ghost()
	_commit("Ramp")


# --- Placing ------------------------------------------------------------------


## Puts everything back as it was before the line or ramp.
func _cancel_placing() -> void:
	if is_instance_valid(_root) and _root.sheet != null:
		var cells: Rect2i = _root.sheet.cancel()
		_root.draw_cells(cells)
		_root.stroke_done(cells)
	_line.clear()
	_ramp_step = RampStep.NONE
	_handle = -1
	_plan = {}
	_hide_ghost()


func _ghost_node() -> MapGhost:
	if not is_instance_valid(_ghost):
		_ghost = MapGhost.new()
		_root.add_child(_ghost, false, Node.INTERNAL_MODE_BACK)
	return _ghost


func _hide_ghost() -> void:
	if is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null


func _above(p: Vector2, lift: float) -> Vector3:
	return Vector3(p.x, _root.ground_height(p) + lift, p.y)


static func _inches(value: float) -> String:
	return String.num(snappedf(value, 0.01))


# --- The brush ring ------------------------------------------------------------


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
		GroundSheet.Brush.DUCKBOARD_RUN:
			return TrenchLayout.RUN_WIDTH / 2.0
	return float(settings[&"radius"])

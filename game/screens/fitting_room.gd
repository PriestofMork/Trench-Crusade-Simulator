class_name FittingRoom
extends Node3D
## Brief 020b: the fitting room, opened from the start screen. Pick a unit,
## a pose and a loadout (any items, or a model of a saved warband), and place
## each item on the figure by hand: handles, mouse, number fields and arrow
## keys. Changes are saved at once (FigureFits) for the scope picked: this
## item on this figure, this kind on this figure, or this item on every
## figure (its grip). A list shows the figure poses and kinds with nothing
## placed yet. Drawing only: the rules never read any of it.
##
## Camera: right drag turns, middle drag pans, the wheel zooms. Left click
## picks an item or grabs a handle. W, E, R: move, rotate, scale handles.
## Arrows and Page Up/Down nudge (Shift: finer). Ctrl+Z, Ctrl+Y: undo, redo.

const START_SCENE: String = "res://game/screens/start_screen.tscn"
const AUTO_POSE: String = "auto"
const SCOPE_NAMES: Dictionary[String, String] = {
	FigureFits.ITEM: "This item on this figure",
	FigureFits.KIND: "This kind on this figure",
	FigureFits.EVERY: "This item on every figure",
}
const SOURCE_NAMES: Dictionary[String, String] = {
	FigureFits.ITEM: "this item's own placement", FigureFits.KIND: "its kind's placement", FigureFits.MARKER: "the marker (nothing saved)",
}
const MOVE_STEP: float = 0.01
const TURN_STEP: float = 5.0
const SCALE_STEP: float = 1.02

var library: FigureLibrary = FigureLibrary.standard()
var fits: FigureFits = FigureFits.standard()
var catalog: ItemCatalog = ItemCatalog.standard()
var units: UnitCatalog = UnitCatalog.standard()

var unit_id: StringName = &""
var pose: String = AUTO_POSE
var item_ids: Array[StringName] = []
var melee: bool = false
var scope: String = FigureFits.ITEM
## The picked item ("" none).
var picked: StringName = &""
var view: FigureView = null

var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _camera: Camera3D
var _yaw: float = 0.5
var _pitch: float = 0.25
var _distance: float = 4.5
var _focus: Vector3 = Vector3(0, 1.0, 0)
var _gizmo: FittingGizmo
var _rim: StandardMaterial3D
## A handle drag: the axis (-1 none), where the mouse began, the item then (world).
var _drag_axis: int = -1
var _drag_start: Vector2 = Vector2.ZERO
var _drag_begin: Transform3D = Transform3D.IDENTITY
## Set while the panels are filled, so their signals change nothing.
var _filling: bool = false

var _unit_pick: OptionButton
var _pose_pick: OptionButton
var _warband_pick: OptionButton
var _ranged_button: Button
var _melee_button: Button
var _item_checks: Dictionary[StringName, CheckBox] = {}
var _size_edit: SpinBox
var _lift_edit: SpinBox
var _parts_box: VBoxContainer
var _picked_box: VBoxContainer
var _picked_title: RichTextLabel
var _slot_pick: OptionButton
var _scope_pick: OptionButton
var _mode_buttons: Array[Button] = []
var _number_edits: Array[SpinBox] = []
var _hide_button: Button
var _copy_pick: OptionButton
var _status: RichTextLabel
var _missing_box: VBoxContainer
var _warband_models: Array[Warband.Entry] = []
var _figure_keys: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_build_world()
	_build_panels()
	var ids: Array[StringName] = library.unit_ids()
	if not ids.is_empty():
		unit_id = ids[0]
	_rebuild()


# --- World --------------------------------------------------------------------


func _build_world() -> void:
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.16, 0.16, 0.18)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.55, 0.58)
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world: WorldEnvironment = WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-50), deg_to_rad(30), 0)
	add_child(sun)
	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.rotation = Vector3(deg_to_rad(-20), deg_to_rad(200), 0)
	fill.light_energy = 0.4
	add_child(fill)
	var floor_mesh: PlaneMesh = PlaneMesh.new()
	floor_mesh.size = Vector2(12, 12)
	var floor_node: MeshInstance3D = MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	var floor_material: StandardMaterial3D = StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.22, 0.21, 0.2)
	floor_node.material_override = floor_material
	add_child(floor_node)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.near = 0.02
	add_child(_camera)
	_rim = StandardMaterial3D.new()
	_rim.albedo_color = ModelView.PLAYER_COLOURS[0]
	_gizmo = FittingGizmo.new()
	add_child(_gizmo)
	_place_camera()


func _place_camera() -> void:
	var offset: Vector3 = Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _distance
	_camera.position = _focus + offset
	_camera.look_at(_focus)


func _process(_delta: float) -> void:
	var part: FigureView.Part = _part()
	_gizmo.visible = part != null and not part.hidden
	if part != null:
		_gizmo.frame = part.grip.global_transform
	_gizmo.update_for(_camera)


# --- The figure -------------------------------------------------------------


## Builds the figure for the picks again (after every change).
func _rebuild() -> void:
	if view != null:
		remove_child(view)
		view.queue_free()
		view = null
	var unit: Unit = units.get_unit(unit_id)
	if unit != null:
		var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, unit.base_mm)
		model.unit = unit
		model.weapons = item_ids.duplicate()
		view = FigureView.create(model, catalog, library, _rim, melee, fits, "" if pose == AUTO_POSE else pose)
	if view != null:
		add_child(view)
	if _part() == null:
		picked = &""
	_fill_panels()


func _part() -> FigureView.Part:
	if view == null:
		return null
	for part: FigureView.Part in view.parts:
		if part.id == picked:
			return part
	return null


## The id a change of `part` is saved under for the scope.
func _scope_id(part: FigureView.Part) -> String:
	return part.kind if scope == FigureFits.KIND else String(part.id)


## The placement record the number fields show: the grip (every figure)
## or the placement on this figure, in the figure's space.
func _record(part: FigureView.Part) -> Transform3D:
	return part.grip.transform if scope == FigureFits.EVERY else part.frame.transform


func _store_record(part: FigureView.Part, transform: Transform3D) -> void:
	if scope == FigureFits.EVERY:
		fits.set_grip(part.id, transform)
	else:
		fits.set_placement(view.key, scope, _scope_id(part), part.slot, transform)


## Saves the item where it is drawn now: `total` is the item (frame and grip)
## in the figure's space.
func _store_total(part: FigureView.Part, total: Transform3D) -> void:
	if scope == FigureFits.EVERY:
		_store_record(part, part.frame.transform.affine_inverse() * total)
	else:
		_store_record(part, total * part.grip.transform.affine_inverse())


# --- Changes ------------------------------------------------------------------


func _begin_change() -> void:
	_undo.append(fits.snapshot())
	_redo.clear()


## Saves the file and shows the result.
func _commit(message: String = "Saved.") -> void:
	var error: String = fits.save()
	_rebuild()
	_status.text = Session.bad(error) if error != "" else message


func undo() -> void:
	if _undo.is_empty():
		return
	_redo.append(fits.snapshot())
	fits.restore(_undo.pop_back())
	_commit("Undone.")


func redo() -> void:
	if _redo.is_empty():
		return
	_undo.append(fits.snapshot())
	fits.restore(_redo.pop_back())
	_commit("Redone.")


## Sets the picked item's record to `transform` (number fields).
func set_record(transform: Transform3D) -> void:
	var part: FigureView.Part = _part()
	if part == null:
		return
	_begin_change()
	_store_record(part, transform)
	_commit()


## Moves, turns or scales the picked item by `change`, in the figure's
## space, about the item's own origin.
func nudge(change: Transform3D) -> void:
	var part: FigureView.Part = _part()
	if part == null:
		return
	var total: Transform3D = part.frame.transform * part.grip.transform
	var moved: Transform3D = Transform3D(change.basis * total.basis, total.origin + change.origin)
	_begin_change()
	_store_total(part, moved)
	_commit()


func choose_slot(slot: String) -> void:
	var part: FigureView.Part = _part()
	if part == null:
		return
	_begin_change()
	fits.set_chosen_slot(view.key, scope, _scope_id(part), part.drawn, slot)
	_commit()


func toggle_hidden() -> void:
	var part: FigureView.Part = _part()
	if part == null:
		return
	_begin_change()
	fits.set_hidden(view.key, part.id, not part.hidden)
	_commit("Hidden on this figure." if not part.hidden else "Shown again.")


## The picked item's placement from the slot on the other side, mirrored
## (the back mirrors itself). Saved for this item or this kind.
func mirror() -> void:
	var part: FigureView.Part = _part()
	if part == null:
		return
	var other: String = FigureFits.opposite(part.slot)
	var source: Transform3D = part.frame.transform
	if other != "":
		var saved: Variant = fits.placement(view.key, part.id, part.kind, other)
		source = saved if saved is Transform3D else view.marker_frame(other, 0, part.grip)
	var saving: String = FigureFits.ITEM if scope == FigureFits.EVERY else scope
	_begin_change()
	fits.set_placement(view.key, saving, part.kind if saving == FigureFits.KIND else String(part.id), part.slot, FigureFits.mirrored(source))
	_commit("Mirrored from %s." % (other if other != "" else "itself"))


## Forgets the picked item's placement and slot choice for the scope.
func reset() -> void:
	var part: FigureView.Part = _part()
	if part == null:
		return
	_begin_change()
	if scope == FigureFits.EVERY:
		fits.set_grip(part.id, Transform3D.IDENTITY)
	else:
		fits.set_placement(view.key, scope, _scope_id(part), part.slot, null)
	fits.set_chosen_slot(view.key, scope, _scope_id(part), part.drawn, "")
	_commit("Reset.")


## Copies what this figure has for the picked item (or its kind) to the
## figure pose `target`.
func copy_to(target: String) -> void:
	var part: FigureView.Part = _part()
	if part == null or target == "" or target == view.key:
		return
	if scope == FigureFits.EVERY:
		_status.text = "This item on every figure is the same on every figure already."
		return
	_begin_change()
	fits.copy_entry(view.key, target, scope, _scope_id(part))
	_commit("Copied to %s." % target)


func set_figure_size(value: float) -> void:
	if view == null:
		return
	_begin_change()
	fits.set_size(view.key, value)
	_commit()


func set_figure_lift(value: float) -> void:
	if view == null:
		return
	_begin_change()
	fits.set_lift(view.key, value)
	_commit()


## Draws the melee set (`on`) or the ranged one.
func draw_melee(on: bool) -> void:
	melee = on
	_rebuild()


func pick_unit(id: StringName) -> void:
	unit_id = id
	_rebuild()


func pick_item(id: StringName) -> void:
	picked = id
	_fill_panels()


func set_items(ids: Array[StringName]) -> void:
	item_ids = ids
	_rebuild()


## Opens a figure pose with one item of `kind` (the list of what is missing).
func open_missing(entry: Dictionary, kind: String) -> void:
	unit_id = StringName(entry["unit"])
	pose = String(entry["pose"])
	var ids: Array[StringName] = []
	if String(entry["with"]) != "":
		ids.append(StringName(entry["with"]))
	var sample: StringName = _sample_of(kind)
	if sample != &"":
		ids.append(sample)
	item_ids = ids
	melee = pose == FigureChoice.MELEE_2H or kind == FigureChoice.ONE_HANDED_MELEE
	picked = sample
	scope = FigureFits.KIND
	_rebuild()


func _sample_of(kind: String) -> StringName:
	for id: StringName in library.item_ids():
		var item: Weapon = catalog.get_item(id)
		if item != null and FigureChoice.kind_of(item, library.item_kind(id)) == kind:
			return id
	return &""


# --- Input --------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_on_motion(event as InputEventMouseMotion)
	elif event is InputEventMouseButton:
		_on_button(event as InputEventMouseButton)
	elif event is InputEventKey and event.is_pressed():
		if _on_key(event as InputEventKey):
			get_viewport().set_input_as_handled()


func _on_motion(motion: InputEventMouseMotion) -> void:
	if _drag_axis != -1:
		var part: FigureView.Part = _part()
		if part != null:
			var world: Transform3D = _gizmo.dragged(_camera, _drag_begin, _drag_axis, _drag_start, motion.position)
			var total: Transform3D = view.body.global_transform.affine_inverse() * world
			if scope == FigureFits.EVERY:
				part.grip.transform = part.frame.transform.affine_inverse() * total
			else:
				part.frame.transform = total * part.grip.transform.affine_inverse()
		return
	if motion.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_yaw -= motion.relative.x * 0.008
		_pitch = clampf(_pitch + motion.relative.y * 0.008, -1.4, 1.4)
		_place_camera()
	elif motion.button_mask & MOUSE_BUTTON_MASK_MIDDLE:
		var right: Vector3 = _camera.global_basis.x
		var up: Vector3 = _camera.global_basis.y
		_focus += (-right * motion.relative.x + up * motion.relative.y) * _distance * 0.0015
		_place_camera()
	else:
		_gizmo.hover_axis = _gizmo.pick(_camera, motion.position)


func _on_button(button: InputEventMouseButton) -> void:
	if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
		_distance = maxf(_distance / 1.1, 0.5)
		_place_camera()
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
		_distance = minf(_distance * 1.1, 30.0)
		_place_camera()
	elif button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			var axis: int = _gizmo.pick(_camera, button.position)
			if axis != -1:
				_drag_axis = axis
				_drag_start = button.position
				_drag_begin = _part().grip.global_transform
				return
			var hit: StringName = _item_at(button.position)
			if hit != &"":
				pick_item(hit)
		elif _drag_axis != -1:
			_drag_axis = -1
			var part: FigureView.Part = _part()
			if part != null:
				var total: Transform3D = view.body.global_transform.affine_inverse() * part.grip.global_transform
				_begin_change()
				_store_total(part, total)
				_commit()


## The item under the mouse (by its bounds), nearest first, or "".
func _item_at(mouse: Vector2) -> StringName:
	if view == null:
		return &""
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var direction: Vector3 = _camera.project_ray_normal(mouse)
	var best: StringName = &""
	var best_distance: float = INF
	for part: FigureView.Part in view.parts:
		if part.hidden:
			continue
		var box: AABB = part.frame.get_parent_node_3d().global_transform * part.frame.transform * FigureView.bounds(part.grip)
		var hit: Variant = box.intersects_ray(from, direction)
		if hit is Vector3 and from.distance_to(hit) < best_distance:
			best_distance = from.distance_to(hit)
			best = part.id
	return best


## Keys: W E R handle modes, arrows and Page Up/Down nudge, Ctrl+Z/Y.
func _on_key(key: InputEventKey) -> bool:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	if key.ctrl_pressed and key.keycode == KEY_Z:
		undo()
		return true
	if key.ctrl_pressed and key.keycode == KEY_Y:
		redo()
		return true
	var modes: Dictionary[Key, FittingGizmo.Mode] = {KEY_W: FittingGizmo.Mode.MOVE, KEY_E: FittingGizmo.Mode.ROTATE, KEY_R: FittingGizmo.Mode.SCALE}
	if modes.has(key.keycode):
		set_mode(modes[key.keycode])
		return true
	var directions: Dictionary[Key, Vector3] = {
		KEY_LEFT: Vector3(-1, 0, 0), KEY_RIGHT: Vector3(1, 0, 0), KEY_UP: Vector3(0, 1, 0),
		KEY_DOWN: Vector3(0, -1, 0), KEY_PAGEUP: Vector3(0, 0, 1), KEY_PAGEDOWN: Vector3(0, 0, -1),
	}
	if not directions.has(key.keycode) or _part() == null:
		return false
	var d: Vector3 = directions[key.keycode]
	var fine: float = 0.2 if key.shift_pressed else 1.0
	match _gizmo.mode:
		FittingGizmo.Mode.MOVE:
			nudge(Transform3D(Basis(), d * MOVE_STEP * fine))
		FittingGizmo.Mode.ROTATE:
			nudge(Transform3D(Basis(d.normalized(), deg_to_rad(TURN_STEP * fine)), Vector3.ZERO))
		FittingGizmo.Mode.SCALE:
			var factor: float = pow(SCALE_STEP, fine * (d.x + d.y + d.z))
			nudge(Transform3D(Basis().scaled(Vector3.ONE * factor), Vector3.ZERO))
	return true


func set_mode(mode: FittingGizmo.Mode) -> void:
	_gizmo.mode = mode
	for i: int in _mode_buttons.size():
		_mode_buttons[i].set_pressed_no_signal(i == mode)


# --- Panels -------------------------------------------------------------------


func _build_panels() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var left: VBoxContainer = _side_panel(layer, true)
	var title_row: HBoxContainer = HBoxContainer.new()
	left.add_child(title_row)
	var title: Label = UiStyle.label("Fitting room", 24, UiStyle.GOLD_COLOUR)
	title.autowrap_mode = TextServer.AUTOWRAP_OFF
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var back: Button = UiStyle.button("Back", "BackButton")
	back.pressed.connect(back_to_start)
	title_row.add_child(back)
	left.add_child(UiStyle.label("Unit", 14, UiStyle.DIM_COLOUR))
	_unit_pick = _option(left, "UnitPick")
	for id: StringName in library.unit_ids():
		var unit: Unit = units.get_unit(id)
		_unit_pick.add_item(unit.name if unit != null else String(id))
		_unit_pick.set_item_metadata(_unit_pick.item_count - 1, id)
	_unit_pick.item_selected.connect(func(index: int) -> void: pick_unit(_unit_pick.get_item_metadata(index)))
	left.add_child(UiStyle.label("Pose", 14, UiStyle.DIM_COLOUR))
	_pose_pick = _option(left, "PosePick")
	for name_: String in [AUTO_POSE] + FigureChoice.POSES:
		_pose_pick.add_item("follows the drawn set" if name_ == AUTO_POSE else name_)
		_pose_pick.set_item_metadata(_pose_pick.item_count - 1, name_)
	_pose_pick.item_selected.connect(func(index: int) -> void:
		pose = _pose_pick.get_item_metadata(index)
		_rebuild()
	)
	var drawn_row: HBoxContainer = HBoxContainer.new()
	left.add_child(drawn_row)
	_ranged_button = UiStyle.button("Ranged drawn", "RangedDrawn")
	_melee_button = UiStyle.button("Melee drawn", "MeleeDrawn")
	for entry: Array in [[_ranged_button, false], [_melee_button, true]]:
		var button: Button = entry[0]
		var on: bool = entry[1]
		button.toggle_mode = true
		button.pressed.connect(func() -> void: draw_melee(on))
		drawn_row.add_child(button)
	left.add_child(UiStyle.label("Loadout of a warband model", 14, UiStyle.DIM_COLOUR))
	_warband_pick = _option(left, "WarbandPick")
	_fill_warband_models()
	_warband_pick.item_selected.connect(func(index: int) -> void:
		if index > 0:
			var entry: Warband.Entry = _warband_models[index - 1]
			unit_id = entry.unit_id
			item_ids = entry.items.duplicate()
			_rebuild()
	)
	left.add_child(UiStyle.label("Items", 14, UiStyle.DIM_COLOUR))
	var item_scroll: ScrollContainer = ScrollContainer.new()
	item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_scroll.custom_minimum_size = Vector2(0, 200)
	left.add_child(item_scroll)
	var item_list: VBoxContainer = VBoxContainer.new()
	item_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_scroll.add_child(item_list)
	var ids: Array[StringName] = library.item_ids()
	ids.sort_custom(func(a: StringName, b: StringName) -> bool: return _item_name(a) < _item_name(b))
	for id: StringName in ids:
		var check: CheckBox = CheckBox.new()
		check.text = _item_name(id)
		check.clip_text = true
		check.focus_mode = Control.FOCUS_NONE
		var item_id: StringName = id
		check.toggled.connect(func(on: bool) -> void:
			if _filling:
				return
			var list: Array[StringName] = item_ids.duplicate()
			list.erase(item_id)
			if on:
				list.append(item_id)
			set_items(list)
		)
		item_list.add_child(check)
		_item_checks[id] = check
	var size_row: HBoxContainer = HBoxContainer.new()
	left.add_child(size_row)
	size_row.add_child(_tag("Figure size"))
	_size_edit = _spin(size_row, 0.3, 3.0, 0.001, set_figure_size, 0.01)
	size_row.add_child(_tag("height"))
	_lift_edit = _spin(size_row, -1.0, 1.0, 0.001, set_figure_lift, 0.01)
	_status = UiStyle.rich(14)
	left.add_child(_status)
	left.add_child(UiStyle.label("Right drag turns, middle drag pans, wheel zooms. W E R: move, rotate, scale. Arrows, Page Up/Down: nudge (Shift finer). Ctrl+Z / Ctrl+Y.", 12, UiStyle.DIM_COLOUR))

	var right: VBoxContainer = _side_panel(layer, false)
	right.add_child(UiStyle.label("On the figure", 14, UiStyle.DIM_COLOUR))
	_parts_box = VBoxContainer.new()
	right.add_child(_parts_box)
	_picked_box = VBoxContainer.new()
	right.add_child(_picked_box)
	_picked_title = UiStyle.rich(15)
	_picked_box.add_child(_picked_title)
	var slot_row: HBoxContainer = HBoxContainer.new()
	_picked_box.add_child(slot_row)
	slot_row.add_child(_tag("Slot"))
	_slot_pick = _option(slot_row, "SlotPick")
	for slot: String in FigureChoice.SLOTS:
		_slot_pick.add_item(slot)
	_slot_pick.item_selected.connect(func(index: int) -> void: choose_slot(FigureChoice.SLOTS[index]))
	_scope_pick = _option(_picked_box, "ScopePick")
	for key: String in SCOPE_NAMES:
		_scope_pick.add_item(SCOPE_NAMES[key])
		_scope_pick.set_item_metadata(_scope_pick.item_count - 1, key)
	_scope_pick.item_selected.connect(func(index: int) -> void:
		scope = _scope_pick.get_item_metadata(index)
		_fill_panels()
	)
	var mode_row: HBoxContainer = HBoxContainer.new()
	_picked_box.add_child(mode_row)
	for entry: Array in [["Move (W)", FittingGizmo.Mode.MOVE], ["Rotate (E)", FittingGizmo.Mode.ROTATE], ["Scale (R)", FittingGizmo.Mode.SCALE]]:
		var button: Button = UiStyle.button(entry[0], "Mode%d" % entry[1])
		button.toggle_mode = true
		var mode: FittingGizmo.Mode = entry[1]
		button.pressed.connect(func() -> void: set_mode(mode))
		mode_row.add_child(button)
		_mode_buttons.append(button)
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	_picked_box.add_child(grid)
	# Fine steps so saved values show as they are; the arrows step coarser.
	for row: Array in [["Position", -10.0, 10.0, 0.01], ["Rotation", -360.0, 360.0, 1.0]]:
		grid.add_child(_tag(row[0]))
		for axis: int in 3:
			_number_edits.append(_spin(grid, row[1], row[2], 0.0001, _on_numbers, row[3]))
	grid.add_child(_tag("Scale"))
	_number_edits.append(_spin(grid, 0.01, 20.0, 0.0001, _on_numbers, 0.01))
	var buttons: HFlowContainer = HFlowContainer.new()
	_picked_box.add_child(buttons)
	_hide_button = UiStyle.button("Hide on this figure", "HideButton")
	_hide_button.pressed.connect(toggle_hidden)
	buttons.add_child(_hide_button)
	for entry: Array in [["Mirror from other side", "MirrorButton", mirror], ["Reset", "ResetButton", reset], ["Undo", "UndoButton", undo], ["Redo", "RedoButton", redo]]:
		var button: Button = UiStyle.button(entry[0], entry[1])
		button.pressed.connect(entry[2])
		buttons.add_child(button)
	var copy_row: HBoxContainer = HBoxContainer.new()
	_picked_box.add_child(copy_row)
	var copy_button: Button = UiStyle.button("Copy to", "CopyButton")
	copy_row.add_child(copy_button)
	_copy_pick = _option(copy_row, "CopyPick")
	for entry: Dictionary in library.figures():
		_copy_pick.add_item(String(entry["key"]))
		_figure_keys.append(String(entry["key"]))
	copy_button.pressed.connect(func() -> void:
		if _copy_pick.selected >= 0:
			copy_to(_figure_keys[_copy_pick.selected])
	)
	right.add_child(UiStyle.label("Nothing placed yet (figure pose: kind)", 14, UiStyle.DIM_COLOUR))
	var missing_scroll: ScrollContainer = ScrollContainer.new()
	missing_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	missing_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	missing_scroll.custom_minimum_size = Vector2(0, 160)
	right.add_child(missing_scroll)
	_missing_box = VBoxContainer.new()
	_missing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missing_scroll.add_child(_missing_box)
	set_mode(FittingGizmo.Mode.MOVE)


func _side_panel(layer: CanvasLayer, left: bool) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	panel.clip_contents = true
	panel.custom_minimum_size = Vector2(330, 0)
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.anchor_left = 0.0 if left else 1.0
	panel.anchor_right = panel.anchor_left
	panel.offset_left = 8.0 if left else -338.0
	panel.offset_right = 338.0 if left else -8.0
	panel.offset_top = 8.0
	panel.offset_bottom = -8.0
	layer.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	return box


## A one-line dim label.
func _tag(text: String) -> Label:
	var label: Label = UiStyle.label(text, 13, UiStyle.DIM_COLOUR)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


func _option(parent: Control, node_name: String) -> OptionButton:
	var option: OptionButton = OptionButton.new()
	option.name = node_name
	option.focus_mode = Control.FOCUS_NONE
	option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	option.fit_to_longest_item = false
	option.clip_text = true
	option.custom_minimum_size = Vector2(60, 0)
	parent.add_child(option)
	return option


func _spin(parent: Control, low: float, high: float, step: float, on_change: Callable, arrow_step: float = 0.0) -> SpinBox:
	var spin: SpinBox = SpinBox.new()
	spin.min_value = low
	spin.max_value = high
	spin.step = step
	spin.custom_arrow_step = arrow_step
	spin.custom_minimum_size = Vector2(66, 0)
	spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spin.select_all_on_focus = true
	spin.value_changed.connect(func(value: float) -> void:
		if not _filling:
			on_change.call(value)
	)
	parent.add_child(spin)
	return spin


func _fill_warband_models() -> void:
	_warband_pick.add_item("(pick one)")
	var rules: Ruleset = Ruleset.standard()
	var errors: PackedStringArray = PackedStringArray()
	for path: String in Warband.files():
		var warband: Warband = Warband.load_file(path, rules.units, rules.items, errors)
		if warband == null:
			continue
		for i: int in warband.size():
			if library.unit_ids().has(warband.entries[i].unit_id):
				_warband_models.append(warband.entries[i])
				_warband_pick.add_item("%s: %s" % [warband.name, warband.entry_text(i, rules.units, rules.items)])


func _item_name(id: StringName) -> String:
	var item: Weapon = catalog.get_item(id)
	return item.name if item != null else String(id)


## Brings the panels in line with the picks and the figure.
func _fill_panels() -> void:
	_filling = true
	var unit_ids: Array[StringName] = library.unit_ids()
	_unit_pick.select(unit_ids.find(unit_id))
	_pose_pick.select(([AUTO_POSE] + FigureChoice.POSES).find(pose))
	_ranged_button.set_pressed_no_signal(not melee)
	_melee_button.set_pressed_no_signal(melee)
	for id: StringName in _item_checks:
		_item_checks[id].set_pressed_no_signal(item_ids.has(id))
	_size_edit.editable = view != null
	_lift_edit.editable = view != null
	if view != null:
		_size_edit.set_value_no_signal(fits.size(view.key))
		_lift_edit.set_value_no_signal(fits.lift(view.key))
	for child: Node in _parts_box.get_children():
		_parts_box.remove_child(child)
		child.queue_free()
	if view == null:
		_parts_box.add_child(UiStyle.label("No figure for this unit and pose.", 14, UiStyle.BAD_COLOUR))
	else:
		_parts_box.add_child(UiStyle.label("Figure pose: %s" % view.key, 13, UiStyle.DIM_COLOUR))
		for part: FigureView.Part in view.parts:
			var text: String = "%s — %s, %s%s" % [
				_item_name(part.id), part.slot, "drawn" if part.drawn else "sheathed", " (hidden)" if part.hidden else ""
			]
			var button: Button = UiStyle.button(text, "Part_%s" % part.id)
			button.clip_text = true
			button.toggle_mode = true
			button.set_pressed_no_signal(part.id == picked)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			var id: StringName = part.id
			button.pressed.connect(func() -> void: pick_item(id))
			_parts_box.add_child(button)
	var part: FigureView.Part = _part()
	_picked_box.visible = part != null
	if part != null:
		var note: String = ""
		if scope == FigureFits.KIND and part.source == FigureFits.ITEM:
			note = "\n[color=#%s]This item has its own placement, which wins over the kind's (Reset it under \"This item on this figure\").[/color]" % UiStyle.BAD_COLOUR.to_html(false)
		_picked_title.text = "[b]%s[/b] (%s)\nPlaced by %s.%s" % [_item_name(part.id), part.kind, SOURCE_NAMES.get(part.source, part.source), note]
		_slot_pick.select(FigureChoice.SLOTS.find(part.slot))
		_scope_pick.select(SCOPE_NAMES.keys().find(scope))
		_scope_pick.set_item_text(1, "This kind on this figure (%s)" % part.kind)
		var record: Transform3D = _record(part)
		var fit: Dictionary = FigureFits.to_fit(record)
		var values: Array = (fit["position"] as Array) + (fit["rotation"] as Array) + [fit["scale"]]
		for i: int in _number_edits.size():
			_number_edits[i].set_value_no_signal(float(values[i]))
		_hide_button.text = "Show on this figure" if part.hidden else "Hide on this figure"
	_fill_missing()
	_filling = false


func _on_numbers(_value: float) -> void:
	var v: Array[float] = []
	for edit: SpinBox in _number_edits:
		v.append(edit.value)
	set_record(FigureFits.from_fit({"position": [v[0], v[1], v[2]], "rotation": [v[3], v[4], v[5]], "scale": v[6]}))


## The figure poses and kinds with no placement yet; each opens that pose
## with an item of that kind.
func _fill_missing() -> void:
	for child: Node in _missing_box.get_children():
		_missing_box.remove_child(child)
		child.queue_free()
	var item_kinds: Dictionary = {}
	for id: StringName in library.item_ids():
		var item: Weapon = catalog.get_item(id)
		if item != null:
			item_kinds[String(id)] = FigureChoice.kind_of(item, library.item_kind(id))
	var count: int = 0
	for entry: Dictionary in library.figures():
		for kind: String in FigureChoice.POSE_KINDS[String(entry["pose"])]:
			if fits.has_kind_placement(String(entry["key"]), kind, item_kinds) or _sample_of(kind) == &"":
				continue
			var button: Button = UiStyle.button("%s: %s" % [entry["key"], kind], "Missing%d" % count)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			button.clip_text = true
			button.add_theme_font_size_override("font_size", 13)
			button.custom_minimum_size = Vector2(0, 26)
			var picked_entry: Dictionary = entry
			var picked_kind: String = kind
			button.pressed.connect(func() -> void: open_missing(picked_entry, picked_kind))
			_missing_box.add_child(button)
			count += 1
	if count == 0:
		_missing_box.add_child(UiStyle.label("Every pose has a placement for its kinds.", 13, UiStyle.GOOD_COLOUR))


func back_to_start() -> void:
	var tree: SceneTree = get_tree()
	var start: Node = load(START_SCENE).instantiate()
	tree.root.add_child(start)
	tree.current_scene = start
	queue_free()

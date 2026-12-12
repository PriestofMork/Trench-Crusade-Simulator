class_name FittingRoom
extends Node3D
## Brief 020e: the fitting room, opened from the start screen. The owner
## poses each rigged model by hand, one pose per PoseCategory the model can
## carry, and sets each category's shared hand markers and where each weapon
## sits on them. Drawing only: the rules never read any of it.
##
## Pose mode: handles on the hands, elbows, shoulders, waist, chest and head
## (and a held shield). A hand drags its arm (ArmIK); an elbow handle sets
## where the elbow points; a shoulder handle swings the clavicle; turning a
## hand turns its forearm. The weapon of the category is drawn through the
## markers; the left hand's gap to its marker is shown.
## Markers mode: the category's weapons together (the picked one solid, the
## others as ghosts) with handles on the two markers and on the weapon.
##
## Keys, as Blender: click a handle to pick it; G moves, R rotates; X, Y, Z
## lock the axis; click or Enter confirms, right click or Esc cancels.
## Ctrl+Z, Ctrl+Shift+Z (Ctrl+Y): undo, redo. Middle drag (or right drag)
## orbits, Shift+middle drag pans, the wheel zooms; numpad 1, 3, 7 look from
## the front, side and top. Every confirmed change is saved at once.

const START_SCENE: String = "res://game/screens/start_screen.tscn"
const POSE: String = "pose"
const MARKERS: String = "markers"

## Handles.
const HAND_R: String = "Right hand"
const HAND_L: String = "Left hand"
const ELBOW_R: String = "Right elbow"
const ELBOW_L: String = "Left elbow"
const SHOULDER_R: String = "Right shoulder"
const SHOULDER_L: String = "Left shoulder"
const WAIST: String = "Waist"
const CHEST: String = "Chest"
const HEAD: String = "Head"
const SHIELD: String = "Shield"
const MARKER_R: String = "Right marker"
const MARKER_L: String = "Left marker"
const WEAPON: String = "Weapon"
## Handles that only turn (G does what R does).
const TURN_ONLY: Array[String] = [WAIST, CHEST, HEAD]

const RIGHT_COLOUR: Color = Color(1.0, 0.35, 0.3)
const LEFT_COLOUR: Color = Color(0.35, 0.9, 0.4)
const BODY_COLOUR: Color = Color(0.4, 0.75, 1.0)
const POLE_COLOUR: Color = Color(0.4, 0.75, 1.0)
const FRONT_COLOUR: Color = Color(1.0, 0.6, 0.2)
const PICKED_COLOUR: Color = Color(1.0, 0.95, 0.4)
const GHOST_ALPHA: float = 0.22
## Shown lengths of a marker's arrows (inches).
const ARROW: float = 0.25
## Where the bench (Markers mode) stands, inches.
const BENCH: Vector3 = Vector3(0, 1.0, 0)
## How far (inches) the left hand may be off its marker and still count as on it.
const ON_MARKER: float = 0.05

var library: FigureLibrary = FigureLibrary.standard()
var fits: FigureFits = FigureFits.standard()
var catalog: ItemCatalog = ItemCatalog.standard()
var units: UnitCatalog = UnitCatalog.standard()

var mode: String = POSE
var unit_id: StringName = &""
var category: String = PoseCategory.RANGED
## Pose mode: the item in the right hand and the one in the left (shield or
## one-handed), &"" none.
var item_id: StringName = &""
var left_id: StringName = &""
## Markers mode: the picked weapon (its key).
var weapon_key: String = ""
var picked: String = ""

var _units_shown: Array[StringName] = []
var _rig_key: String = ""
var _body: Node3D = null
var _skeleton: Skeleton3D = null
var _sockets: Dictionary[String, RigPosing.Socket] = {}
var _scale: float = 1.0
var _hand_library: Dictionary = {}
var _held: Node3D = null
var _bench: Node3D = null
## The weapon frames shown (Pose mode): the category frame and the left hand's gap.
var _frame: Transform3D = Transform3D.IDENTITY
var _gap: float = -1.0

var _camera: Camera3D
var _yaw: float = 0.5
var _pitch: float = 0.15
var _distance: float = 4.0
var _focus: Vector3 = Vector3(0, 1.0, 0)
var _gizmo: FittingGizmo
var _orbiting: bool = false
var _panning: bool = false

## The transform under way ({} none): "how" (G or R), "axis" (-1, 0, 1, 2),
## "mouse" (start), "at" (the handle's start, world), "bones" (snapshot),
## "value" (the handle's own start value).
var _tf: Dictionary = {}
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _filling: bool = false

var _unit_pick: OptionButton
var _mode_buttons: Dictionary[String, Button] = {}
var _category_pick: OptionButton
var _item_pick: OptionButton
var _left_pick: OptionButton
var _weapon_pick: OptionButton
var _finger_picks: Dictionary[String, OptionButton] = {}
var _pose_box: VBoxContainer
var _marker_box: VBoxContainer
var _handle_box: HFlowContainer
var _status: RichTextLabel
var _categories_shown: Array[String] = []
var _items_shown: Array[StringName] = []
var _lefts_shown: Array[StringName] = []
var _weapons_shown: Array[String] = []


func _ready() -> void:
	for id: StringName in library.rigged_unit_ids():
		if library.rig_path(id) != "" and units.get_unit(id) != null:
			_units_shown.append(id)
	_units_shown.sort_custom(func(a: StringName, b: StringName) -> bool: return units.get_unit(a).name < units.get_unit(b).name)
	_hand_library = library.pose_library()
	_build_world()
	_build_panels()
	if not _units_shown.is_empty():
		pick_unit(_units_shown[0])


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
	_camera.fov = 35.0
	_camera.near = 0.01
	add_child(_camera)
	_gizmo = FittingGizmo.new()
	add_child(_gizmo)
	_bench = Node3D.new()
	_bench.name = "Bench"
	_bench.position = BENCH
	add_child(_bench)
	_place_camera()


func _place_camera() -> void:
	var offset: Vector3 = Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch)) * _distance
	_camera.position = _focus + offset
	_camera.look_at(_focus)


func _process(_delta: float) -> void:
	_draw()


## Builds the picked unit's figure again (its rig at its true size).
func _build_figure() -> void:
	if _body != null:
		_body.free()
		_body = null
		_skeleton = null
		_held = null
	var path: String = library.rig_path(unit_id)
	var scene: PackedScene = load(path) as PackedScene if path != "" else null
	if scene == null:
		return
	_body = scene.instantiate() as Node3D
	_skeleton = RigPosing.skeleton_of(_body)
	if _skeleton == null:
		_body.free()
		_body = null
		return
	_rig_key = FigureLibrary.key_of(path)
	var unit: Unit = units.get_unit(unit_id)
	_scale = RiggedFigure.scale_for_base(unit.base_mm, fits, _rig_key, _skeleton)
	_sockets = RiggedFigure.sockets_for(_skeleton, fits, _rig_key)
	_body.scale = Vector3.ONE * _scale
	_body.position.y = fits.rig_lift(_rig_key) - RiggedFigure._sole(_skeleton) * _scale
	add_child(_body)
	_held = Node3D.new()
	_held.name = "Held"
	_skeleton.add_child(_held)
	var height: float = RiggedFigure.height_for(unit.base_mm) * fits.rig_size(_rig_key)
	_focus = Vector3(0, height * 0.6, 0)
	_distance = height * 2.6


## Shows the pose (from the fits) and the items again.
func _refresh() -> void:
	_body.visible = mode == POSE if _body != null else false
	_bench.visible = mode == MARKERS
	if mode == POSE:
		_apply_pose()
		_show_held()
	else:
		_show_bench()
	_fill_panels()


func _record() -> Dictionary:
	return fits.pose_record(_rig_key, category)


func _apply_pose() -> void:
	if _skeleton != null:
		RiggedFigure.apply_pose(_skeleton, _record(), _hand_library)


## The weapons in the hands (Pose mode), from the bones as they are now.
func _show_held() -> void:
	if _held == null:
		return
	for child: Node in _held.get_children():
		child.free()
	_gap = -1.0
	var k: float = fits.item_scale(_rig_key) / _scale
	var right_hand: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_R])
	var left_hand: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_L])
	var markers: Array[GripMarks.Hand] = PoseCategory.markers(fits, category)
	var two: bool = PoseCategory.two_handed(category)
	_frame = PoseCategory.place(right_hand, left_hand if two else null, markers[0], markers[1] if two else null, k)
	if two:
		_gap = PoseCategory.gap(_frame, left_hand, markers[1]) * _scale
	if item_id != &"":
		var key: String = library.weapon_key(item_id)
		_add_item(_held, item_id, _frame * PoseCategory.weapon_fit(fits, key, category), 1.0)
	if left_id != &"":
		var item: Weapon = catalog.get_item(left_id)
		var key: String = library.weapon_key(left_id)
		var frame: Transform3D
		if item.kind == Weapon.Kind.SHIELD:
			frame = RiggedFigure.shield_frame(_skeleton, _sockets, fits.grips(key), fits.grips(key).size * k, _record())
		else:
			var own: String = PoseCategory.of_item(item, library)
			var left_frame: Transform3D = PoseCategory.place(left_hand, null, PoseCategory.markers(fits, own)[0], null, k)
			frame = left_frame * PoseCategory.weapon_fit(fits, key, own)
		_add_item(_held, left_id, frame, 1.0)


## Every weapon of the category on the bench (Markers mode).
func _show_bench() -> void:
	for child: Node in _bench.get_children():
		child.free()
	for key: String in _weapons_shown:
		var id: StringName = _item_of_key(key)
		if id == &"":
			continue
		_add_item(_bench, id, PoseCategory.weapon_fit(fits, key, category), 1.0 if key == weapon_key else GHOST_ALPHA)
	if _focus != BENCH:
		_focus = BENCH
		_distance = 2.2
		_place_camera()


func _add_item(parent: Node3D, id: StringName, transform: Transform3D, alpha: float) -> void:
	var scene: PackedScene = load(library.item_path(id)) as PackedScene
	if scene == null:
		return
	var holder: Node3D = Node3D.new()
	holder.transform = transform
	holder.add_child(scene.instantiate())
	parent.add_child(holder)
	if alpha < 1.0:
		for node: Node in holder.find_children("*", "MeshInstance3D", true, false):
			var ghost: StandardMaterial3D = StandardMaterial3D.new()
			ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ghost.albedo_color = Color(0.8, 0.85, 1.0, alpha)
			ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			(node as MeshInstance3D).material_override = ghost


func _item_of_key(key: String) -> StringName:
	for id: StringName in library.item_ids():
		if library.weapon_key(id) == key and catalog.get_item(id) != null:
			return id
	return &""


# --- Handles ---------------------------------------------------------------------


## The handles shown in this mode: name to world position.
func _handles() -> Dictionary[String, Vector3]:
	var result: Dictionary[String, Vector3] = {}
	if mode == MARKERS:
		var markers: Array[GripMarks.Hand] = PoseCategory.markers(fits, category)
		result[MARKER_R] = _bench.global_transform * markers[0].at
		if markers[1] != null:
			result[MARKER_L] = _bench.global_transform * markers[1].at
		if weapon_key != "":
			var path: String = library.item_path(_item_of_key(weapon_key))
			var centre: Vector3 = RiggedFigure.extent_of(path).get_center() if path != "" else Vector3.ZERO
			result[WEAPON] = _bench.global_transform * (PoseCategory.weapon_fit(fits, weapon_key, category) * centre)
		return result
	if _skeleton == null:
		return result
	var to_world: Transform3D = _skeleton.global_transform
	for side: String in ArmIK.SIDES:
		var right: bool = side == RigPosing.RIGHT
		var grip: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_R if right else RigPosing.GRIP_L])
		if grip != null:
			result[HAND_R if right else HAND_L] = to_world * grip.at
		result[ELBOW_R if right else ELBOW_L] = to_world * ArmIK.elbow_of(_skeleton, side)
		result[SHOULDER_R if right else SHOULDER_L] = to_world * ArmIK.shoulder_of(_skeleton, side)
	for entry: Array in [[WAIST, "Spine"], [CHEST, _chest_bone()], [HEAD, "Head"]]:
		var bone: int = _skeleton.find_bone(String(entry[1]))
		if bone != -1:
			result[entry[0]] = to_world * RigPosing.global_pose(_skeleton, bone).origin
	if left_id != &"" and catalog.get_item(left_id).kind == Weapon.Kind.SHIELD:
		var mark: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.SHIELD])
		if mark != null:
			result[SHIELD] = to_world * mark.at
	return result


func _chest_bone() -> String:
	for name_: String in ["UpperChest", "Chest"]:
		if _skeleton != null and _skeleton.find_bone(name_) != -1:
			return name_
	return "Spine"


func _colour(handle: String) -> Color:
	if handle.begins_with("Right"):
		return RIGHT_COLOUR
	if handle.begins_with("Left"):
		return LEFT_COLOUR
	return BODY_COLOUR


func _draw() -> void:
	_gizmo.clear()
	var handles: Dictionary[String, Vector3] = _handles()
	for name_: String in handles:
		_gizmo.handle(name_, handles[name_], PICKED_COLOUR if name_ == picked else _colour(name_))
	_gizmo.hover = picked
	if mode == MARKERS:
		var markers: Array[GripMarks.Hand] = PoseCategory.markers(fits, category)
		for i: int in 2:
			if markers[i] != null:
				_draw_marker(_bench.global_transform, markers[i], RIGHT_COLOUR if i == 0 else LEFT_COLOUR)
	elif _skeleton != null and item_id != &"":
		var markers: Array[GripMarks.Hand] = PoseCategory.markers(fits, category)
		var to_world: Transform3D = _skeleton.global_transform * _frame
		for i: int in 2:
			if markers[i] != null and (i == 0 or PoseCategory.two_handed(category)):
				_draw_marker(to_world, markers[i], RIGHT_COLOUR if i == 0 else LEFT_COLOUR)
		if markers[1] != null and PoseCategory.two_handed(category) and handles.has(HAND_L):
			var bad: bool = _gap > ON_MARKER
			_gizmo.line(to_world * markers[1].at, handles[HAND_L], UiStyle.BAD_COLOUR if bad else UiStyle.GOOD_COLOUR)
	if not _tf.is_empty() and int(_tf["axis"]) != -1:
		var axis: Vector3 = Vector3.ZERO
		axis[int(_tf["axis"])] = 1.0
		var at: Vector3 = _tf["at"]
		_gizmo.line(at - axis * 3.0, at + axis * 3.0, [RIGHT_COLOUR, LEFT_COLOUR, POLE_COLOUR][int(_tf["axis"])])
	_gizmo.draw(_camera)


## A marker (in the space `space`): its point, the line through the fist and
## the knuckles' arrow.
func _draw_marker(space: Transform3D, mark: GripMarks.Hand, colour: Color) -> void:
	var at: Vector3 = space * mark.at
	var b: Basis = space.basis.orthonormalized()
	_gizmo.cross(at, colour, _camera)
	# The frame is in inches (times the figure's item scale): arrows ARROW long.
	var reach: float = ARROW * space.basis.get_scale().x
	_gizmo.line(at - b * mark.pole * reach, at + b * mark.pole * reach, POLE_COLOUR)
	_gizmo.arrow(at, at + b * mark.front * reach, FRONT_COLOUR, _camera)


# --- Input ------------------------------------------------------------------------


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event as InputEventKey)
	elif event is InputEventMouseButton:
		_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_mouse_motion(event as InputEventMouseMotion)


func _key(event: InputEventKey) -> void:
	var key: Key = event.keycode
	if event.ctrl_pressed and key == KEY_Z:
		redo() if event.shift_pressed else undo()
		return
	if event.ctrl_pressed and key == KEY_Y:
		redo()
		return
	match key:
		KEY_G:
			_start(picked, "G")
		KEY_R:
			_start(picked, "R")
		KEY_X, KEY_Y, KEY_Z:
			if not _tf.is_empty():
				var axis: int = [KEY_X, KEY_Y, KEY_Z].find(key)
				_tf["axis"] = -1 if int(_tf["axis"]) == axis else axis
				_update(get_viewport().get_mouse_position())
		KEY_ENTER, KEY_KP_ENTER:
			_confirm()
		KEY_ESCAPE:
			_cancel()
		KEY_KP_1:
			_view(0.0, 0.0)
		KEY_KP_3:
			_view(PI / 2.0, 0.0)
		KEY_KP_7:
			_view(0.0, PI / 2.0 - 0.01)


func _view(yaw: float, pitch: float) -> void:
	_yaw = yaw
	_pitch = pitch
	_place_camera()


func _mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
		_distance = maxf(_distance * 0.9, 0.3)
		_place_camera()
	elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
		_distance = minf(_distance * 1.1, 30.0)
		_place_camera()
	elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if not _tf.is_empty():
			_confirm()
		else:
			picked = _gizmo.pick(_camera, event.position)
			_fill_status()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not _tf.is_empty():
			_cancel()
		else:
			_orbiting = event.pressed
	elif event.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = event.pressed and event.shift_pressed
		_orbiting = event.pressed and not event.shift_pressed


func _mouse_motion(event: InputEventMouseMotion) -> void:
	if not _tf.is_empty():
		_update(event.position)
	elif _orbiting:
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.008, -1.5, 1.5)
		_place_camera()
	elif _panning:
		var s: float = _distance * 0.0015
		_focus += (-_camera.global_basis.x * event.relative.x + _camera.global_basis.y * event.relative.y) * s
		_place_camera()


# --- Transforms ---------------------------------------------------------------------


func _start(handle: String, how: String) -> void:
	var handles: Dictionary[String, Vector3] = _handles()
	if handle == "" or not handles.has(handle) or not _tf.is_empty():
		return
	if TURN_ONLY.has(handle):
		how = "R"
	if handle == ELBOW_R or handle == ELBOW_L:
		how = "G"
	_tf = {
		"handle": handle, "how": how, "axis": -1, "mouse": get_viewport().get_mouse_position(), "at": handles[handle],
		"bones": RigPosing.snapshot(_skeleton) if _skeleton != null else [], "data": fits.snapshot(),
	}
	_fill_status()


## The move or turn the mouse asks for, in world space.
func _world_change(mouse: Vector2) -> Transform3D:
	var at: Vector3 = _tf["at"]
	var start: Vector2 = _tf["mouse"]
	var axis_index: int = int(_tf["axis"])
	var axis: Vector3 = Vector3.ZERO
	if axis_index != -1:
		axis[axis_index] = 1.0
	if String(_tf["how"]) == "G":
		var move: Vector3
		if axis_index == -1:
			move = FittingGizmo.on_plane(_camera, mouse, at) - FittingGizmo.on_plane(_camera, start, at)
		else:
			move = axis * (_along(mouse, at, axis) - _along(start, at, axis))
		return Transform3D(Basis(), move)
	var centre: Vector2 = _camera.unproject_position(at)
	var a0: float = (start - centre).angle()
	var a1: float = (mouse - centre).angle()
	var turn_axis: Vector3 = _camera.global_basis.z if axis_index == -1 else axis
	var sign_: float = 1.0 if turn_axis.dot(_camera.global_basis.z) >= 0.0 else -1.0
	var turn: Basis = Basis(turn_axis, -(a1 - a0) * sign_)
	return Transform3D(turn, at - turn * at)


## How far along the line through `at` (direction `axis`) the mouse ray comes closest.
func _along(mouse: Vector2, at: Vector3, axis: Vector3) -> float:
	var o: Vector3 = _camera.project_ray_origin(mouse)
	var d: Vector3 = _camera.project_ray_normal(mouse)
	var w: Vector3 = at - o
	var b: float = axis.dot(d)
	var denominator: float = 1.0 - b * b
	if absf(denominator) < 0.000001:
		return 0.0
	return (b * d.dot(w) - axis.dot(w)) / denominator


## `change` (world) in the space whose global transform is `space`.
static func _in_space(change: Transform3D, space: Transform3D) -> Transform3D:
	return space.affine_inverse() * change * space


func _update(mouse: Vector2) -> void:
	if _tf.is_empty():
		return
	var change: Transform3D = _world_change(mouse)
	var handle: String = _tf["handle"]
	fits.restore(_tf["data"])
	if mode == MARKERS:
		var t: Transform3D = _in_space(change, _bench.global_transform)
		if handle == WEAPON:
			fits.set_weapon_fit(weapon_key, t * PoseCategory.weapon_fit(fits, weapon_key, category))
		else:
			var side: String = PoseCategory.RIGHT if handle == MARKER_R else PoseCategory.LEFT
			var mark: GripMarks.Hand = PoseCategory.markers(fits, category)[0 if handle == MARKER_R else 1]
			fits.set_category_marker(category, side, GripMarks.Hand.new(t * mark.at, t.basis * mark.pole, t.basis * mark.front))
		_show_bench()
		return
	RigPosing.restore(_skeleton, _tf["bones"])
	var s: Transform3D = _in_space(change, _skeleton.global_transform)
	match handle:
		HAND_R, HAND_L:
			var side: String = RigPosing.RIGHT if handle == HAND_R else RigPosing.LEFT
			var hand: Transform3D = s * ArmIK.hand_of(_skeleton, side)
			ArmIK.solve(_skeleton, side, hand.orthonormalized(), ArmIK.elbow_of(_skeleton, side))
		ELBOW_R, ELBOW_L:
			var side: String = RigPosing.RIGHT if handle == ELBOW_R else RigPosing.LEFT
			ArmIK.solve(_skeleton, side, ArmIK.hand_of(_skeleton, side), s * ArmIK.elbow_of(_skeleton, side))
		SHOULDER_R, SHOULDER_L:
			var side: String = RigPosing.RIGHT if handle == SHOULDER_R else RigPosing.LEFT
			if String(_tf["how"]) == "G":
				ArmIK.aim_shoulder(_skeleton, side, s * ArmIK.shoulder_of(_skeleton, side))
			else:
				ArmIK.turn_bone(_skeleton, side + "Shoulder", s.basis)
		WAIST:
			ArmIK.turn_bone(_skeleton, "Spine", s.basis)
		CHEST:
			ArmIK.turn_bone(_skeleton, _chest_bone(), s.basis)
		HEAD:
			ArmIK.turn_bone(_skeleton, "Head", s.basis)
		SHIELD:
			var mark: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.SHIELD])
			var at: Transform3D = Transform3D(GripMarks._frame(mark.pole, mark.front), mark.at)
			var record: Dictionary = _record().duplicate(true)
			var nudge: Transform3D = FigureFits.from_matrix(record["shield"]) if record.get("shield") is Dictionary else Transform3D.IDENTITY
			record["shield"] = FigureFits.to_matrix(at.affine_inverse() * s * at * nudge)
			_keep_pose(record)
	_show_held()


## Ends the transform, keeping it: the bones (or marks) saved.
func _confirm() -> void:
	if _tf.is_empty():
		return
	var before: Dictionary = _tf["data"]
	if mode == POSE:
		_keep_pose(_record().duplicate(true))
	_tf = {}
	_push_undo(before)
	_save()
	_fill_status()


func _cancel() -> void:
	if _tf.is_empty():
		return
	fits.restore(_tf["data"])
	_tf = {}
	_refresh()


## Saves the bones as they are now into the category's pose (`record`:
## its other keys).
func _keep_pose(record: Dictionary) -> void:
	if record.is_empty():
		var hands: Array = PoseCategory.HAND_POSES.get(category, ["", ""])
		record["hands"] = {RigPosing.RIGHT: hands[0], RigPosing.LEFT: hands[1]}
	record["bones"] = ArmIK.read_bones(_skeleton)
	fits.set_pose(_rig_key, category, record)


func _push_undo(before: Dictionary) -> void:
	_undo.append(before)
	_redo.clear()


func undo() -> void:
	if _undo.is_empty() or not _tf.is_empty():
		return
	_redo.append(fits.snapshot())
	fits.restore(_undo.pop_back())
	_save()
	_refresh()


func redo() -> void:
	if _redo.is_empty() or not _tf.is_empty():
		return
	_undo.append(fits.snapshot())
	fits.restore(_redo.pop_back())
	_save()
	_refresh()


func _save() -> void:
	var error: String = fits.save()
	if error != "":
		push_error(error)


## A change made with a button: kept, saved, undoable.
func _change(action: Callable) -> void:
	if not _tf.is_empty():
		return
	var before: Dictionary = fits.snapshot()
	action.call()
	_push_undo(before)
	_save()
	_refresh()


# --- Actions --------------------------------------------------------------------------


func pick_unit(id: StringName) -> void:
	unit_id = id
	picked = ""
	_build_figure()
	_categories_shown = _categories_of(units.get_unit(id))
	if not _categories_shown.has(category):
		category = _categories_shown[0] if not _categories_shown.is_empty() else PoseCategory.ONE_HANDED
	pick_category(category)


func pick_mode(value: String) -> void:
	mode = value
	picked = ""
	if mode == POSE and _skeleton != null:
		var unit: Unit = units.get_unit(unit_id)
		var height: float = RiggedFigure.height_for(unit.base_mm) * fits.rig_size(_rig_key)
		_focus = Vector3(0, height * 0.6, 0)
		_place_camera()
	_refresh()


func pick_category(value: String) -> void:
	category = value
	_items_shown = _items_of(category, true)
	item_id = _items_shown[0] if not _items_shown.is_empty() else &""
	_lefts_shown = _left_items()
	left_id = &""
	_weapons_shown = _weapon_keys(category)
	if not _weapons_shown.has(weapon_key):
		weapon_key = _weapons_shown[0] if not _weapons_shown.is_empty() else ""
	_refresh()


## Mirrors one arm onto the other.
func mirror(from: String) -> void:
	_change(func() -> void:
		_apply_pose()
		ArmIK.mirror(_skeleton, from, RigPosing.LEFT if from == RigPosing.RIGHT else RigPosing.RIGHT, _sockets)
		_keep_pose(_record().duplicate(true))
	)


## Puts the left hand on the weapon's left marker.
func snap_left() -> void:
	var markers: Array[GripMarks.Hand] = PoseCategory.markers(fits, category)
	if markers[1] == null:
		return
	_change(func() -> void:
		_apply_pose()
		# The weapon turns toward the left hand, moving its marker: a few rounds settle it.
		for round_: int in 6:
			_show_held()
			var target: GripMarks.Hand = PoseCategory.left_target(_frame, markers[1])
			ArmIK.solve(_skeleton, RigPosing.LEFT, ArmIK.hand_for(target, _sockets[RigPosing.GRIP_L]), ArmIK.elbow_of(_skeleton, RigPosing.LEFT))
		_keep_pose(_record().duplicate(true))
	)


## Back to the figure as sculpted for this category.
func reset_pose() -> void:
	_change(func() -> void: fits.set_pose(_rig_key, category, {}))


func set_fingers(side: String, pose: String) -> void:
	_change(func() -> void:
		_apply_pose()
		var record: Dictionary = _record().duplicate(true)
		if record.is_empty():
			_keep_pose(record)
			record = _record().duplicate(true)
		record.get_or_add("hands", {})[side] = pose
		fits.set_pose(_rig_key, category, record)
	)


## The picked weapon back on its 020c grip.
func reset_weapon() -> void:
	_change(func() -> void: fits.set_weapon_fit(weapon_key, null))


func reset_markers() -> void:
	_change(func() -> void:
		fits.set_category_marker(category, PoseCategory.RIGHT, null)
		fits.set_category_marker(category, PoseCategory.LEFT, null)
	)


# --- What a unit carries -----------------------------------------------------------------


## The categories `unit` can carry something of (one-handed always).
func _categories_of(unit: Unit) -> Array[String]:
	var result: Array[String] = []
	for name_: String in PoseCategory.ALL:
		if name_ == PoseCategory.ONE_HANDED or not _items_of(name_, true, unit).is_empty():
			result.append(name_)
	return result


## The items of `name_` (the unit's own when `own`), with a scene, by name.
func _items_of(name_: String, own: bool, unit: Unit = null) -> Array[StringName]:
	if unit == null:
		unit = units.get_unit(unit_id)
	var result: Array[StringName] = []
	for id: StringName in library.item_ids():
		var item: Weapon = catalog.get_item(id)
		if item == null or library.item_path(id) == "" or item.kind == Weapon.Kind.SHIELD:
			continue
		if PoseCategory.of_item(item, library) != name_:
			continue
		if own and unit != null and not _can_carry(unit, item):
			continue
		result.append(id)
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return catalog.get_item(a).name < catalog.get_item(b).name)
	return result


## What may be in the left hand: shields, and one-handed items in the one-handed pose.
func _left_items() -> Array[StringName]:
	var unit: Unit = units.get_unit(unit_id)
	var result: Array[StringName] = []
	for id: StringName in library.item_ids():
		var item: Weapon = catalog.get_item(id)
		if item == null or library.item_path(id) == "" or (unit != null and not _can_carry(unit, item)):
			continue
		if item.kind == Weapon.Kind.SHIELD or (category == PoseCategory.ONE_HANDED and PoseCategory.of_item(item, library) == PoseCategory.ONE_HANDED):
			result.append(id)
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return catalog.get_item(a).name < catalog.get_item(b).name)
	return result


## The weapon keys of a category (every item's, not only one unit's).
func _weapon_keys(name_: String) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in _items_of(name_, false):
		var key: String = library.weapon_key(id)
		if key != "" and not result.has(key):
			result.append(key)
	result.sort()
	return result


func _can_carry(unit: Unit, item: Weapon) -> bool:
	var context: LoadoutRule.Context = LoadoutRule.Context.new(unit, [item], catalog, {})
	return LoadoutRule.first_error(item.restrictions, context, item) == "" and LoadoutRule.first_error(unit.equipment_rules, context, item) == ""


# --- Panels ---------------------------------------------------------------------------------


func _build_panels() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	add_child(layer)
	var left: VBoxContainer = _side_panel(layer)
	var title_row: HBoxContainer = HBoxContainer.new()
	left.add_child(title_row)
	var title: Label = UiStyle.label("Fitting room", 24, UiStyle.GOLD_COLOUR)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(title)
	var back: Button = UiStyle.button("Back", "BackButton")
	back.pressed.connect(back_to_start)
	title_row.add_child(back)
	left.add_child(_tag("Model"))
	_unit_pick = _option(left, func(index: int) -> void: pick_unit(_units_shown[index]))
	var mode_row: HBoxContainer = HBoxContainer.new()
	left.add_child(mode_row)
	for entry: Array in [[POSE, "Pose"], [MARKERS, "Markers"]]:
		var button: Button = UiStyle.button(String(entry[1]), "Mode%s" % entry[1])
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value: String = entry[0]
		button.pressed.connect(func() -> void: pick_mode(value))
		mode_row.add_child(button)
		_mode_buttons[value] = button
	left.add_child(_tag("Category"))
	_category_pick = _option(left, func(index: int) -> void: pick_category(_categories_shown[index]))

	_pose_box = VBoxContainer.new()
	left.add_child(_pose_box)
	_pose_box.add_child(_tag("Right hand holds"))
	_item_pick = _option(_pose_box, func(index: int) -> void:
		item_id = _items_shown[index - 1] if index > 0 else &""
		_refresh())
	_pose_box.add_child(_tag("Left hand holds"))
	_left_pick = _option(_pose_box, func(index: int) -> void:
		left_id = _lefts_shown[index - 1] if index > 0 else &""
		_refresh())
	for side: String in ArmIK.SIDES:
		_pose_box.add_child(_tag("%s fingers" % side))
		var finger_side: String = side
		_finger_picks[side] = _option(_pose_box, func(index: int) -> void:
			set_fingers(finger_side, "" if index == 0 else RigPosing.HAND_POSES[index - 1]))
	var mirror_row: HBoxContainer = HBoxContainer.new()
	_pose_box.add_child(mirror_row)
	_small_button(mirror_row, "Right arm → left", func() -> void: mirror(RigPosing.RIGHT))
	_small_button(mirror_row, "Left arm → right", func() -> void: mirror(RigPosing.LEFT))
	var pose_row: HBoxContainer = HBoxContainer.new()
	_pose_box.add_child(pose_row)
	_small_button(pose_row, "Snap left hand", snap_left)
	_small_button(pose_row, "Reset pose", reset_pose)

	_marker_box = VBoxContainer.new()
	left.add_child(_marker_box)
	_marker_box.add_child(_tag("Weapon"))
	_weapon_pick = _option(_marker_box, func(index: int) -> void:
		weapon_key = _weapons_shown[index]
		_refresh())
	var marker_row: HBoxContainer = HBoxContainer.new()
	_marker_box.add_child(marker_row)
	_small_button(marker_row, "Reset weapon", reset_weapon)
	_small_button(marker_row, "Reset markers", reset_markers)

	left.add_child(_tag("Handles"))
	_handle_box = HFlowContainer.new()
	left.add_child(_handle_box)
	_status = UiStyle.rich(14)
	_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_status)
	left.add_child(UiStyle.label(
		"Click a handle, then G move / R rotate, X Y Z lock an axis, click or Enter confirm, right click or Esc cancel. "
		+ "Ctrl+Z undo, Ctrl+Shift+Z redo. Middle or right drag orbit, Shift+middle pan, wheel zoom, numpad 1 3 7 views.",
		12, UiStyle.DIM_COLOUR))


func _side_panel(layer: CanvasLayer) -> VBoxContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiStyle.panel())
	panel.clip_contents = true
	panel.custom_minimum_size = Vector2(330, 0)
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 8.0
	panel.offset_right = 338.0
	panel.offset_top = 8.0
	panel.offset_bottom = -8.0
	layer.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	return box


func _tag(text: String) -> Label:
	return UiStyle.label(text, 13, UiStyle.DIM_COLOUR)


func _option(parent: Control, on_pick: Callable) -> OptionButton:
	var pick: OptionButton = OptionButton.new()
	pick.focus_mode = Control.FOCUS_NONE
	pick.fit_to_longest_item = false
	pick.item_selected.connect(func(index: int) -> void:
		if not _filling:
			on_pick.call(index))
	parent.add_child(pick)
	return pick


func _small_button(parent: Control, text: String, on_press: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(on_press)
	parent.add_child(button)


func _fill_panels() -> void:
	_filling = true
	_unit_pick.clear()
	for id: StringName in _units_shown:
		_unit_pick.add_item(units.get_unit(id).name)
	_unit_pick.select(_units_shown.find(unit_id))
	for value: String in _mode_buttons:
		_mode_buttons[value].set_pressed_no_signal(value == mode)
	_category_pick.clear()
	for name_: String in _categories_shown:
		var done: bool = fits.has_pose(_rig_key, name_)
		_category_pick.add_item("%s%s" % [PoseCategory.NAMES[name_], "" if done or mode == MARKERS else "  (not posed)"])
	_category_pick.select(_categories_shown.find(category))
	_pose_box.visible = mode == POSE
	_marker_box.visible = mode == MARKERS
	_fill_list(_item_pick, _items_shown, item_id)
	_fill_list(_left_pick, _lefts_shown, left_id)
	var hands: Dictionary = _record().get("hands", {})
	for side: String in _finger_picks:
		var pick: OptionButton = _finger_picks[side]
		pick.clear()
		pick.add_item("As sculpted")
		for pose: String in RigPosing.HAND_POSES:
			pick.add_item(pose.capitalize())
		pick.select(RigPosing.HAND_POSES.find(String(hands.get(side, ""))) + 1)
	_weapon_pick.clear()
	for key: String in _weapons_shown:
		_weapon_pick.add_item(key)
	_weapon_pick.select(_weapons_shown.find(weapon_key))
	for child: Node in _handle_box.get_children():
		child.free()
	for name_: String in _handles():
		var handle: String = name_
		_small_button(_handle_box, name_, func() -> void:
			picked = handle
			_fill_status())
	_filling = false
	_fill_status()


func _fill_list(pick: OptionButton, ids: Array[StringName], current: StringName) -> void:
	pick.clear()
	pick.add_item("Nothing")
	for id: StringName in ids:
		pick.add_item(catalog.get_item(id).name)
	pick.select(ids.find(current) + 1)


func _fill_status() -> void:
	var lines: PackedStringArray = PackedStringArray()
	if not _tf.is_empty():
		var axis: int = int(_tf["axis"])
		lines.append("[color=#ffe066]%s %s%s[/color]" % [
			"Moving" if String(_tf["how"]) == "G" else "Turning", _tf["handle"], "" if axis == -1 else " along %s" % "XYZ"[axis]])
	elif picked != "":
		lines.append("Picked: [b]%s[/b] (G move, R rotate)" % picked)
	else:
		lines.append("Click a handle to pick it.")
	if mode == POSE:
		if not fits.has_pose(_rig_key, category):
			lines.append("[color=#9a9a9e]No pose yet: the figure as sculpted. Any change starts one.[/color]")
		if _gap >= 0.0:
			var colour: String = "#8ce68c" if _gap <= ON_MARKER else "#ff806b"
			lines.append("Left hand off its marker: [color=%s]%.2f\"[/color]" % [colour, _gap])
		var missing: PackedStringArray = PackedStringArray()
		for name_: String in _categories_shown:
			if not fits.has_pose(_rig_key, name_):
				missing.append(PoseCategory.NAMES[name_])
		if not missing.is_empty():
			lines.append("[color=#9a9a9e]Not posed yet: %s[/color]" % ", ".join(missing))
	else:
		lines.append("Markers are shared by every weapon of the category; move each weapon onto them.")
	_status.text = "\n".join(lines)


func back_to_start() -> void:
	var tree: SceneTree = get_tree()
	var start: Node = load(START_SCENE).instantiate()
	tree.root.add_child(start)
	tree.current_scene = start
	queue_free()

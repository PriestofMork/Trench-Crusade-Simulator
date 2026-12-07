class_name FittingRoom
extends Node3D
## Briefs 020b and 020c: the fitting room, opened from the start screen.
## Figure tab: put hand and sheath marks on a figure pose. Weapon tab: set
## a weapon's type (one-handed, two-handed, two-handed ranged), put its grip
## marks on it and set its true size. Try tab: a unit, pose and
## loadout with the weapons clipped live, each second hand's gap shown,
## pins, "cannot hold" and nudges. The Missing list names unmarked hands
## and weapons and, per unit, the two-handed weapons no pose can hold (the
## models to ask for). Changes are saved at once (FigureFits), with undo.
## Drawing only: the rules never read any of it.
##
## Camera: right drag turns, middle drag pans, the wheel zooms. Left click on
## the model puts the picked mark there (in the middle of a thin part such
## as a handle or a fist); drag a square to set a pole's end or an arrow.
## Ctrl+Z, Ctrl+Y: undo, redo.
##
## Brief 020d, the armoury check: a rigged figure is listed in the Figure
## tab with its sockets (a grip in each hand, the shield on the left
## forearm, the back, the hips, the thigh), each standard (made from its
## bone) until set; the Weapon tab adds each grip's hand pose; the Try tab
## shows the stance used and the off hand's reach error, pins an item to a
## stance and reloads the stance library; the Missing list names every
## warband loadout a rig cannot hold, and why.

const START_SCENE: String = "res://game/screens/start_screen.tscn"
enum Tab { FIGURE, WEAPON, TRY }
const TAB_NAMES: Array[String] = ["Figure", "Weapon", "Try"]
const BEST_POSE: String = ""
const MARK_NAMES: Dictionary[String, String] = {
	GripMarks.RIGHT_HAND: "Right hand", GripMarks.LEFT_HAND: "Left hand", GripMarks.BACK: "Back (long weapons)",
	GripMarks.SHIELD_BACK: "Back (shield)", GripMarks.LEFT_HIP: "Left hip", GripMarks.RIGHT_HIP: "Right hip",
}
const WEAPON_MARK_NAMES: Dictionary[String, String] = {
	GripMarks.GRIP: "Grip (main hand; pistol grip)", GripMarks.SECOND: "Second point (other hand; barrel front)",
	GripMarks.BARREL: "Barrel back (ranged)", GripMarks.SLING: "Sling point",
}
const TYPE_NAMES: Dictionary[String, String] = {
	"": "by the item", GripMarks.ONE: "One-handed", GripMarks.TWO: "Two-handed", GripMarks.RANGED: "Two-handed ranged",
}
const SOCKET_NAMES: Dictionary[String, String] = {
	RigPosing.GRIP_R: "Right hand grip", RigPosing.GRIP_L: "Left hand grip", RigPosing.SHIELD: "Shield (left forearm)",
	RigPosing.BACK: "Back", RigPosing.HIP_L: "Left hip", RigPosing.HIP_R: "Right hip", RigPosing.THIGH: "Thigh holster",
}
const NONE: String = "none"
const MARKED: String = "marked"
## Shown lengths of directions, in the marks' own units.
const POLE_LENGTH: float = 0.25
const FRONT_LENGTH: float = 0.15
const WEAPON_ARROW: float = 0.15
## A click through a part thinner than this puts the mark in its middle.
const THIN: float = 0.15
const GOOD: Color = Color(0.4, 0.95, 0.4)
const BAD: Color = Color(1.0, 0.35, 0.3)
const POINT_COLOUR: Color = Color(1.0, 1.0, 1.0)
const POLE_COLOUR: Color = Color(0.4, 0.75, 1.0)
const FRONT_COLOUR: Color = Color(1.0, 0.55, 0.2)
const DIM: Color = Color(0.6, 0.6, 0.6)

var library: FigureLibrary = FigureLibrary.standard()
var fits: FigureFits = FigureFits.standard()
var catalog: ItemCatalog = ItemCatalog.standard()
var units: UnitCatalog = UnitCatalog.standard()

var tab: Tab = Tab.FIGURE
## Figure tab: the pose (an entry of library.figures()) and the mark picked.
var figure_index: int = 0
var figure_mark: String = GripMarks.RIGHT_HAND
## Weapon tab: the weapon (its marks key) and the mark picked.
var weapon: String = ""
var weapon_mark: String = GripMarks.GRIP
## Try tab.
var unit_id: StringName = &""
var pose_path: String = BEST_POSE
var item_ids: Array[StringName] = []
var melee: bool = false
var picked: StringName = &""

var view: FigureView = null
var _weapon_node: Node3D = null
var _figures: Array[Dictionary] = []
var _weapons: PackedStringArray = PackedStringArray()
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _camera: Camera3D
var _yaw: float = 0.5
var _pitch: float = 0.25
var _distance: float = 4.5
var _focus: Vector3 = Vector3(0, 1.0, 0)
var _gizmo: FittingGizmo
var _rim: StandardMaterial3D
var _triangles: Dictionary[RID, TriangleMesh] = {}
## The handle being dragged ("" none).
var _dragging: String = ""
var _filling: bool = false

var _tab_buttons: Array[Button] = []
var _tab_boxes: Array[VBoxContainer] = []
var _figure_pick: OptionButton
var _mark_pick: OptionButton
var _mark_kind: OptionButton
var _main_pick: OptionButton
var _copy_pick: OptionButton
var _size_edit: SpinBox
var _lift_edit: SpinBox
var _weapon_pick: OptionButton
var _weapon_mark_pick: OptionButton
var _weapon_kind: OptionButton
var _weapon_type: OptionButton
var _weapon_size: SpinBox
var _unit_pick: OptionButton
var _pose_pick: OptionButton
var _warband_pick: OptionButton
var _ranged_button: Button
var _melee_button: Button
var _item_checks: Dictionary[StringName, CheckBox] = {}
var _margin_edit: SpinBox
var _fields_title: RichTextLabel
var _fields: GridContainer
var _field_ids: Array[String] = []
var _field_edits: Array[SpinBox] = []
var _parts_box: VBoxContainer
var _picked_box: VBoxContainer
var _picked_title: RichTextLabel
var _pin_buttons: Array[Button] = []
var _nudge_edits: Array[SpinBox] = []
var _status: RichTextLabel
var _missing_box: VBoxContainer
var _missing_text: String = ""
var _warband_models: Array[Warband.Entry] = []
var _pose_paths: Array[String] = []
var _mark_names: Dictionary[String, String] = MARK_NAMES
var _main_row: HBoxContainer
var _copy_row: HBoxContainer
var _pin_row: HFlowContainer
var _hand_pose_picks: Dictionary[String, OptionButton] = {}
var _stance_pin_pick: OptionButton
## A posed copy of each rig for the Missing list (rig path to its scene).
var _check_rigs: Dictionary[String, Node3D] = {}


func _ready() -> void:
	_figures = library.figures()
	for id: StringName in library.rigged_unit_ids():
		var rig: String = library.rig_path(id)
		if rig != "":
			_figures.append({"key": FigureLibrary.key_of(rig), "unit": String(id), "pose": "rig", "with": "", "path": "", "rig": true})
	for id: StringName in library.item_ids():
		var key: String = library.weapon_key(id)
		if key != "" and not _weapons.has(key):
			_weapons.append(key)
	_weapons.sort()
	if not _weapons.is_empty():
		weapon = _weapons[0]
	var ids: Array[StringName] = _unit_ids()
	if not ids.is_empty():
		unit_id = ids[0]
	_build_world()
	_build_panels()
	_rebuild()
	_fill_missing()


func _exit_tree() -> void:
	for rig: Node3D in _check_rigs.values():
		rig.free()
	_check_rigs.clear()


## The units with a figure, static or rigged.
func _unit_ids() -> Array[StringName]:
	var ids: Array[StringName] = library.unit_ids()
	for id: StringName in library.rigged_unit_ids():
		if not ids.has(id):
			ids.append(id)
	return ids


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
	floor_node.name = "Floor"
	floor_node.mesh = floor_mesh
	var floor_material: StandardMaterial3D = StandardMaterial3D.new()
	floor_material.albedo_color = Color(0.22, 0.21, 0.2)
	floor_node.material_override = floor_material
	add_child(floor_node)
	_camera = Camera3D.new()
	_camera.fov = 40.0
	_camera.near = 0.01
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
	_draw_overlay()


# --- What is shown ------------------------------------------------------------


## Builds what the tab shows again (after every change).
func _rebuild() -> void:
	if view != null:
		remove_child(view)
		view.queue_free()
		view = null
	if _weapon_node != null:
		remove_child(_weapon_node)
		_weapon_node.queue_free()
		_weapon_node = null
	match tab:
		Tab.FIGURE:
			var entry: Dictionary = _figure_entry()
			if not entry.is_empty():
				view = _make_view(StringName(entry["unit"]), _with_items(entry), false, String(entry["path"]))
		Tab.WEAPON:
			_weapon_node = _make_weapon()
		Tab.TRY:
			view = _make_view(unit_id, item_ids, melee, pose_path)
			if _part() == null:
				picked = &""
	if view != null:
		add_child(view)
	if _weapon_node != null:
		add_child(_weapon_node)
	_fill_panels()


func _make_view(id: StringName, ids: Array[StringName], drawn_melee: bool, path: String) -> FigureView:
	var unit: Unit = units.get_unit(id)
	if unit == null:
		return null
	var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, unit.base_mm)
	model.unit = unit
	model.weapons = ids.duplicate()
	return FigureView.create(model, catalog, library, _rim, drawn_melee, fits, path)


## The weapon alone, at its true size, a little above the floor.
func _make_weapon() -> Node3D:
	var path: String = _weapon_path(weapon)
	var scene: PackedScene = load(path) as PackedScene if path != "" else null
	if scene == null:
		return null
	var node: Node3D = Node3D.new()
	node.name = "Weapon"
	node.add_child(scene.instantiate())
	node.scale = Vector3.ONE * fits.grips(weapon).size
	node.position = Vector3(0, 1.0, 0)
	return node


func _weapon_path(key: String) -> String:
	for id: StringName in library.item_ids():
		if library.weapon_key(id) == key:
			return library.item_path(id)
	return ""


## The items selecting a pose's "with" group (machine armour).
func _with_items(entry: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	if String(entry.get("with", "")) != "":
		ids.append(StringName(entry["with"]))
	return ids


func _figure_entry() -> Dictionary:
	return _figures[figure_index] if figure_index < _figures.size() else {}


func _figure_key() -> String:
	return String(_figure_entry().get("key", ""))


func _part() -> FigureView.Part:
	if view == null:
		return null
	for part: FigureView.Part in view.parts:
		if part.id == picked:
			return part
	return null


## The marks' space in the world: the pose's body or the weapon.
func _space() -> Transform3D:
	if tab == Tab.WEAPON:
		return _weapon_node.global_transform if _weapon_node != null else Transform3D.IDENTITY
	if _is_rig() and _skeleton() != null:
		return _skeleton().global_transform
	return view.body.global_transform if view != null else Transform3D.IDENTITY


## Whether the Figure tab shows a rigged figure (sockets, not marks).
func _is_rig() -> bool:
	return tab == Tab.FIGURE and bool(_figure_entry().get("rig", false))


## The shown figure's skeleton (rigged figures), or null.
func _skeleton() -> Skeleton3D:
	return RigPosing.skeleton_of(view.body) if view != null and view.rig != null else null


## The picked socket as posed now (the skeleton's space), or null.
func _socket_mark() -> GripMarks.Hand:
	var skeleton: Skeleton3D = _skeleton()
	if skeleton == null or not view.rig_sockets.has(figure_mark):
		return null
	return RigPosing.posed(skeleton, view.rig_sockets[figure_mark])


## Saves the picked socket as `hand` (the skeleton's space), on its bone.
func _set_socket(hand: GripMarks.Hand) -> void:
	var skeleton: Skeleton3D = _skeleton()
	if skeleton == null or not view.rig_sockets.has(figure_mark):
		return
	var s: RigPosing.Socket = RigPosing.socket_at(skeleton, figure_mark, view.rig_sockets[figure_mark].bone, hand)
	view.rig_sockets[figure_mark] = s
	fits.set_socket(_figure_key(), figure_mark, s)


# --- The marks being edited -----------------------------------------------------


## The picked mark's editable points: [id, label, value (its own space),
## anchor (for a direction; null for a point)].
func _points() -> Array[Array]:
	var result: Array[Array] = []
	if tab == Tab.FIGURE:
		var hand: GripMarks.Hand = _socket_mark() if _is_rig() else fits.mark(_figure_key(), figure_mark)
		if hand != null:
			result.append(["at", "At", hand.at, null])
			result.append(["pole", "Vector", hand.pole, hand.at])
			result.append(["front", "Front", hand.front, hand.at])
	elif tab == Tab.WEAPON:
		var record: Dictionary = fits.weapon_record(weapon)
		var grips: GripMarks.Grips = fits.grips(weapon)
		if not record.has(weapon_mark):
			return result
		match weapon_mark:
			GripMarks.GRIP:
				result.append([GripMarks.GRIP, "At", grips.grip, null])
				if grips.guessed_type() == GripMarks.ONE or not grips.has_second:
					result.append([GripMarks.AXIS, "Axis", grips.axis, grips.grip])
				result.append([GripMarks.FRONT, "Front", grips.front, grips.grip])
			GripMarks.SECOND:
				result.append([GripMarks.SECOND, "At", grips.second, null])
			GripMarks.BARREL:
				result.append([GripMarks.BARREL, "At", grips.barrel, null])
			GripMarks.SLING:
				result.append([GripMarks.SLING, "At", grips.sling, null])
	return result


## Sets one of the picked mark's points (see _points()); a direction is
## normalised.
func _set_point(id: String, value: Vector3) -> void:
	if tab == Tab.FIGURE:
		var hand: GripMarks.Hand = _socket_mark() if _is_rig() else fits.mark(_figure_key(), figure_mark)
		if hand == null:
			return
		match id:
			"at":
				hand.at = value
			"pole":
				hand.pole = value.normalized()
			"front":
				hand.front = value.normalized()
		if _is_rig():
			_set_socket(hand)
		else:
			fits.set_mark(_figure_key(), figure_mark, hand)
		return
	var direction: bool = id == GripMarks.AXIS or id == GripMarks.FRONT
	fits.set_weapon_mark(weapon, id, GripMarks.arr(value.normalized() if direction else value))


## Whether the picked mark is set (NONE, MARKED), and setting it.
func _mark_kind_now() -> String:
	if _is_rig():
		return NONE if fits.socket_record(_figure_key(), figure_mark) == null else MARKED
	if tab == Tab.FIGURE:
		return NONE if fits.mark(_figure_key(), figure_mark) == null else MARKED
	return MARKED if fits.weapon_record(weapon).has(weapon_mark) else NONE


func set_mark_kind(kind: String) -> void:
	_begin_change()
	if _is_rig():
		# Not set: the standard socket from the bone is used again.
		if kind == NONE:
			fits.set_socket(_figure_key(), figure_mark, null)
		elif fits.socket_record(_figure_key(), figure_mark) == null and view != null and view.rig_sockets.has(figure_mark):
			fits.set_socket(_figure_key(), figure_mark, view.rig_sockets[figure_mark])
	elif tab == Tab.FIGURE:
		var hand: GripMarks.Hand = fits.mark(_figure_key(), figure_mark)
		if kind == NONE:
			hand = null
		elif hand == null:
			hand = GripMarks.Hand.new(_default_at(), Vector3.UP if GripMarks.HANDS.has(figure_mark) else Vector3.DOWN, Vector3(0, 0, 1))
		fits.set_mark(_figure_key(), figure_mark, hand)
	else:
		var record: Dictionary = fits.weapon_record(weapon, true)
		if kind == NONE:
			record.erase(weapon_mark)
			if weapon_mark == GripMarks.GRIP:
				record.erase(GripMarks.AXIS)
				record.erase(GripMarks.FRONT)
		elif not record.has(weapon_mark):
			_place_weapon_mark(record, _default_weapon_point())
	_commit()


func set_weapon_type(type: String) -> void:
	_begin_change()
	fits.set_weapon_mark(weapon, "type", type if type != "" else null)
	_commit()


## Where a new mark goes before it is clicked into place.
func _default_at() -> Vector3:
	var defaults: Dictionary[String, Vector3] = {
		GripMarks.RIGHT_HAND: Vector3(-0.3, 0.9, 0.15), GripMarks.LEFT_HAND: Vector3(0.3, 0.9, 0.15),
		GripMarks.BACK: Vector3(0, 1.1, -0.3), GripMarks.SHIELD_BACK: Vector3(0, 1.0, -0.3),
		GripMarks.LEFT_HIP: Vector3(0.25, 0.75, 0), GripMarks.RIGHT_HIP: Vector3(-0.25, 0.75, 0),
	}
	return defaults.get(figure_mark, Vector3(0, 1, 0))


## Where a new weapon mark goes before it is clicked into place: the grip
## at the weapon's middle, the others a way along its longest side.
func _default_weapon_point() -> Vector3:
	var grips: GripMarks.Grips = fits.grips(weapon)
	var box: AABB = _weapon_box()
	var start: Vector3 = grips.grip if grips.marked else box.get_center()
	var steps: Dictionary[String, float] = {GripMarks.SECOND: 0.3, GripMarks.BARREL: 0.1}
	return start + box.get_longest_axis().normalized() * box.get_longest_axis_size() * steps.get(weapon_mark, 0.0)


func _weapon_box() -> AABB:
	if _weapon_node != null and _weapon_node.get_child_count() > 0:
		return FigureView.bounds(_weapon_node.get_child(0) as Node3D)
	return AABB(Vector3(-0.5, -0.05, -0.05), Vector3(1, 0.1, 0.1))


## Puts the picked weapon mark at `at` (its own space). A new grip gets its
## axis along the weapon's longest side and its front square to it.
func _place_weapon_mark(record: Dictionary, at: Vector3) -> void:
	record[weapon_mark] = GripMarks.arr(at)
	if weapon_mark == GripMarks.GRIP:
		var longest: Vector3 = _weapon_box().get_longest_axis().normalized()
		if not record.has(GripMarks.AXIS):
			record[GripMarks.AXIS] = GripMarks.arr(longest)
		if not record.has(GripMarks.FRONT):
			record[GripMarks.FRONT] = GripMarks.arr(Vector3.UP if absf(longest.y) < 0.9 else Vector3.BACK)


# --- Changes ------------------------------------------------------------------


func _begin_change() -> void:
	_undo.append(fits.snapshot())
	_redo.clear()


## Saves the file and shows the result.
func _commit(message: String = "Saved.") -> void:
	var error: String = fits.save()
	_rebuild()
	_fill_missing()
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


## The picked figure mark from the other side, mirrored.
func mirror_mark() -> void:
	if _is_rig():
		_mirror_socket()
		return
	var others: Dictionary[String, String] = {
		GripMarks.RIGHT_HAND: GripMarks.LEFT_HAND, GripMarks.LEFT_HAND: GripMarks.RIGHT_HAND,
		GripMarks.LEFT_HIP: GripMarks.RIGHT_HIP, GripMarks.RIGHT_HIP: GripMarks.LEFT_HIP,
	}
	var source: GripMarks.Hand = fits.mark(_figure_key(), others.get(figure_mark, figure_mark))
	if source == null:
		_status.text = "Nothing on the other side to mirror."
		return
	_begin_change()
	fits.set_mark(_figure_key(), figure_mark, source.mirrored())
	_commit("Mirrored.")


## A rig's socket from the other side's, mirrored at rest (the rest is the
## same T-pose for every rig, so left and right mirror across x).
func _mirror_socket() -> void:
	var others: Dictionary[String, String] = {
		RigPosing.GRIP_R: RigPosing.GRIP_L, RigPosing.GRIP_L: RigPosing.GRIP_R,
		RigPosing.HIP_L: RigPosing.HIP_R, RigPosing.HIP_R: RigPosing.HIP_L,
	}
	var skeleton: Skeleton3D = _skeleton()
	if skeleton == null or not others.has(figure_mark):
		_status.text = "This socket has no other side."
		return
	var source: RigPosing.Socket = view.rig_sockets[others[figure_mark]]
	var target: RigPosing.Socket = view.rig_sockets[figure_mark]
	var from: Transform3D = RigPosing.global_rest(skeleton, skeleton.find_bone(source.bone)).orthonormalized()
	var to: Transform3D = RigPosing.global_rest(skeleton, skeleton.find_bone(target.bone)).orthonormalized().affine_inverse()
	var mirrored: GripMarks.Hand = GripMarks.Hand.new(from * source.hand.at, from.basis * source.hand.pole, from.basis * source.hand.front).mirrored()
	var s: RigPosing.Socket = RigPosing.Socket.new()
	s.name = figure_mark
	s.bone = target.bone
	s.standard = false
	s.hand = GripMarks.Hand.new(to * mirrored.at, to.basis * mirrored.pole, to.basis * mirrored.front)
	_begin_change()
	fits.set_socket(_figure_key(), figure_mark, s)
	_commit("Mirrored.")


## Copies every mark of this pose to the pose `target`.
func copy_marks_to(target: String) -> void:
	if target == "" or target == _figure_key():
		return
	for entry: Dictionary in _figures:
		if String(entry["key"]) == target and entry.get("rig", false):
			_status.text = "A rigged figure has sockets, not marks: set them in its own entry."
			return
	_begin_change()
	fits.copy_marks(_figure_key(), target)
	_commit("Marks copied to %s." % target)


func set_main_hand(hand: String) -> void:
	_begin_change()
	fits.set_main_hand(_figure_key(), hand)
	_commit()


func set_figure_size(value: float) -> void:
	_begin_change()
	if _is_rig():
		fits.set_rig_size(_figure_key(), value)
	else:
		fits.set_size(_figure_key(), value)
	_commit()


func set_figure_lift(value: float) -> void:
	_begin_change()
	if _is_rig():
		fits.set_rig_lift(_figure_key(), value)
	else:
		fits.set_lift(_figure_key(), value)
	_commit()


## Sets the picked weapon's hand pose for a grip ("main_pose",
## "support_pose"); "" goes back to the pose by kind.
func set_hand_pose(grip: String, pose: String) -> void:
	_begin_change()
	fits.set_weapon_mark(weapon, grip, pose if pose != "" else null)
	_commit()


## Pins the picked item to a stance on rigged figures ("" unpins).
func set_stance_pin(stance: String) -> void:
	if picked == &"":
		return
	_begin_change()
	fits.set_stance_pin(String(picked), stance)
	_commit()


## Reads the stance library again (after it was exported from Blender).
func reload_stances() -> void:
	RigPosing.reload_stances(library.stances_path())
	RigPosing.reload_stances(library.hand_poses_path())
	_rebuild()
	_fill_missing()
	_status.text = "Stance library reloaded." if library.stances_path() != "" else Session.bad("No stance library.")


func set_weapon_size(value: float) -> void:
	_begin_change()
	fits.weapon_record(weapon, true)["size"] = value
	_commit()


func set_margin(value: float) -> void:
	_begin_change()
	fits.set_margin(value)
	_commit()


## Pins or unpins the shown pose to the picked item (`by_kind`: its kind),
## or marks it "cannot hold" (`list_name` "cannot").
func toggle_listed(list_name: String, by_kind: bool) -> void:
	var part: FigureView.Part = _part()
	if part == null or view == null:
		return
	var id: String = part.kind if by_kind else String(part.id)
	_begin_change()
	fits.set_listed(view.key, list_name, id, not fits.listed(view.key, list_name).has(id))
	_commit()


func set_nudge(transform: Variant) -> void:
	var part: FigureView.Part = _part()
	if part == null or view == null:
		return
	_begin_change()
	fits.set_nudge(view.key, part.id, transform)
	_commit()


func pick_tab(index: int) -> void:
	tab = index as Tab
	_dragging = ""
	if tab == Tab.WEAPON:
		_focus = Vector3(0, 1.0, 0)
		_distance = 2.0
	else:
		_focus = Vector3(0, 0.95, 0)
		_distance = 3.2
	_place_camera()
	_rebuild()


func pick_figure(index: int) -> void:
	figure_index = index
	_rebuild()


func pick_weapon(key: String) -> void:
	weapon = key
	_rebuild()


func pick_unit(id: StringName) -> void:
	unit_id = id
	pose_path = BEST_POSE
	_rebuild()


func pick_item(id: StringName) -> void:
	picked = id
	_fill_panels()


func set_items(ids: Array[StringName]) -> void:
	item_ids = ids
	_rebuild()


func draw_melee(on: bool) -> void:
	melee = on
	_rebuild()


## Opens the Try tab with a unit and a loadout (the Missing list).
func open_try(id: StringName, ids: Array[StringName], drawn_melee: bool) -> void:
	unit_id = id
	item_ids = ids
	melee = drawn_melee
	pose_path = BEST_POSE
	picked = ids[-1] if not ids.is_empty() else &""
	pick_tab(Tab.TRY)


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
	if _dragging != "":
		_drag_to(motion.position)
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
		_gizmo.hover = _gizmo.pick(_camera, motion.position)


func _on_button(button: InputEventMouseButton) -> void:
	if button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
		_distance = maxf(_distance / 1.1, 0.2)
		_place_camera()
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
		_distance = minf(_distance * 1.1, 30.0)
		_place_camera()
	elif button.button_index == MOUSE_BUTTON_LEFT:
		if button.pressed:
			var handle: String = _gizmo.pick(_camera, button.position) if tab != Tab.TRY else ""
			if handle != "":
				_begin_change()
				_dragging = handle
				return
			click(button.position)
		elif _dragging != "":
			_dragging = ""
			_commit()


## A left click on the model: puts the picked mark there (Figure, Weapon) or
## picks the item under the mouse (Try).
func click(mouse: Vector2) -> void:
	if tab == Tab.TRY:
		var hit: StringName = _item_at(mouse)
		if hit != &"":
			pick_item(hit)
		return
	var root: Node3D = _weapon_node if tab == Tab.WEAPON else (view.body if view != null else null)
	if root == null:
		return
	var at: Variant = surface_point(root, _camera.project_ray_origin(mouse), _camera.project_ray_normal(mouse))
	if not at is Vector3:
		return
	var local: Vector3 = _space().affine_inverse() * (at as Vector3)
	_begin_change()
	if _is_rig():
		var mark: GripMarks.Hand = _socket_mark()
		if mark != null:
			mark.at = local
			_set_socket(mark)
	elif tab == Tab.FIGURE:
		var hand: GripMarks.Hand = fits.mark(_figure_key(), figure_mark)
		if hand == null:
			hand = GripMarks.Hand.new(local, Vector3.UP if GripMarks.HANDS.has(figure_mark) else Vector3.DOWN, Vector3(0, 0, 1))
		hand.at = local
		fits.set_mark(_figure_key(), figure_mark, hand)
	else:
		_place_weapon_mark(fits.weapon_record(weapon, true), local)
	_commit("Placed.")


## Where the ray first meets the meshes under `root` (world), in the middle
## of the part it enters if that part is thin; or null.
func surface_point(root: Node3D, from: Vector3, direction: Vector3) -> Variant:
	var entry: Variant = _ray(root, from, direction)
	if not entry is Vector3:
		return null
	var exit: Variant = _ray(root, (entry as Vector3) + direction * 0.002, direction)
	if exit is Vector3 and (entry as Vector3).distance_to(exit) < THIN:
		return ((entry as Vector3) + (exit as Vector3)) / 2.0
	return entry


func _ray(root: Node3D, from: Vector3, direction: Vector3) -> Variant:
	var best: Variant = null
	var best_distance: float = INF
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = node
		if mesh_instance.mesh == null or not mesh_instance.is_visible_in_tree() \
				or mesh_instance.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var rid: RID = mesh_instance.mesh.get_rid()
		if not _triangles.has(rid):
			_triangles[rid] = mesh_instance.mesh.generate_triangle_mesh()
		var inverse: Transform3D = mesh_instance.global_transform.affine_inverse()
		var hit: Dictionary = _triangles[rid].intersect_ray(inverse * from, (inverse.basis * direction).normalized())
		if hit.is_empty():
			continue
		var world: Vector3 = mesh_instance.global_transform * (hit["position"] as Vector3)
		var distance: float = from.distance_to(world)
		if distance < best_distance:
			best_distance = distance
			best = world
	return best


## Drags the handle `_dragging` to the mouse.
func _drag_to(mouse: Vector2) -> void:
	var space: Transform3D = _space()
	for point: Array in _points():
		if point[0] != _dragging:
			continue
		var value: Vector3 = point[2]
		var through: Vector3 = space * (value if point[3] == null else (point[3] as Vector3) + value * _arrow_length(point[0]))
		var world: Vector3 = FittingGizmo.on_plane(_camera, mouse, through)
		var local: Vector3 = space.affine_inverse() * world
		_set_point(point[0], local if point[3] == null else local - (point[3] as Vector3))
		_fill_fields()
		return


func _arrow_length(id: String) -> float:
	if tab == Tab.WEAPON:
		return WEAPON_ARROW
	return POLE_LENGTH if id == "pole" else FRONT_LENGTH


## The item under the mouse (by its bounds), nearest first, or "".
func _item_at(mouse: Vector2) -> StringName:
	if view == null:
		return &""
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var direction: Vector3 = _camera.project_ray_normal(mouse)
	var best: StringName = &""
	var best_distance: float = INF
	for part: FigureView.Part in view.parts:
		var box: AABB = part.frame.global_transform * FigureView.bounds(part.grip)
		var hit: Variant = box.intersects_ray(from, direction)
		if hit is Vector3 and from.distance_to(hit) < best_distance:
			best_distance = from.distance_to(hit)
			best = part.id
	return best


func _on_key(key: InputEventKey) -> bool:
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return false
	if key.ctrl_pressed and key.keycode == KEY_Z:
		undo()
		return true
	if key.ctrl_pressed and key.keycode == KEY_Y:
		redo()
		return true
	return false


# --- Overlay ---------------------------------------------------------------------


func _draw_overlay() -> void:
	_gizmo.clear()
	match tab:
		Tab.FIGURE:
			if _is_rig() and _skeleton() != null:
				for name_: String in view.rig_sockets:
					var mark: GripMarks.Hand = RigPosing.posed(_skeleton(), view.rig_sockets[name_])
					if mark != null:
						_draw_hand(mark, name_ == figure_mark)
			elif view != null:
				for name_: String in GripMarks.FIGURE_MARKS:
					var hand: GripMarks.Hand = fits.mark(_figure_key(), name_) if fits.has_figure(_figure_key()) else view.marks.get(name_)
					if hand != null:
						_draw_hand(hand, name_ == figure_mark)
		Tab.WEAPON:
			if _weapon_node != null:
				_draw_grips()
		Tab.TRY:
			_draw_try()
	_gizmo.draw(_camera)


func _draw_hand(hand: GripMarks.Hand, active: bool) -> void:
	var space: Transform3D = _space()
	var at: Vector3 = space * hand.at
	_gizmo.cross(at, POINT_COLOUR if active else DIM, _camera)
	_gizmo.line(space * (hand.at - hand.pole * POLE_LENGTH), space * (hand.at + hand.pole * POLE_LENGTH), POLE_COLOUR if active else DIM)
	_gizmo.arrow(at, space * (hand.at + hand.front * FRONT_LENGTH), FRONT_COLOUR if active else DIM, _camera)
	if active:
		_add_handles()


func _draw_grips() -> void:
	var record: Dictionary = fits.weapon_record(weapon)
	_draw_weapon_marks(_space(), fits.grips(weapon), true, func(name_: String) -> bool: return name_ == weapon_mark and record.has(name_))
	_add_handles()


func _add_handles() -> void:
	var space: Transform3D = _space()
	for point: Array in _points():
		var value: Vector3 = point[2]
		var at: Vector3 = space * (value if point[3] == null else (point[3] as Vector3) + value * _arrow_length(point[0]))
		_gizmo.handle(point[0], at, POINT_COLOUR)


## Every hand and sheath mark of the pose, each item's grip marks where it
## was clipped to (the picked item bright, the others dim) and, for each
## item held two-handed, a line from the second hand to its grip (green
## within the margin, else red).
func _draw_try() -> void:
	if view == null:
		return
	var space: Transform3D = _space()
	var skeleton: Skeleton3D = _skeleton()
	if skeleton != null:
		for name_: String in [RigPosing.GRIP_R, RigPosing.GRIP_L, RigPosing.SHIELD]:
			var mark: GripMarks.Hand = RigPosing.posed(skeleton, view.rig_sockets[name_])
			if mark != null:
				_draw_mark(skeleton.global_transform, mark, true)
	for name_: String in GripMarks.FIGURE_MARKS:
		var hand: GripMarks.Hand = view.marks.get(name_)
		if hand != null:
			_draw_mark(space, hand, GripMarks.HANDS.has(name_))
	for part: FigureView.Part in view.parts:
		var grips: GripMarks.Grips = fits.grips(part.weapon)
		var to_world: Transform3D = part.frame.global_transform
		_draw_weapon_marks(to_world, grips, part.id == picked)
		# A rigged figure's off hand is bent onto its grip: its error is listed.
		if part.gap < 0.0 or part.main_hand == "" or view.rig != null:
			continue
		var other: GripMarks.Hand = view.marks.get(GripMarks.LEFT_HAND if part.main_hand == GripMarks.RIGHT_HAND else GripMarks.RIGHT_HAND)
		if other == null:
			continue
		var kind: String = grips.guessed_type()
		var from: Vector3 = grips.held_from(kind)
		var to: Vector3 = grips.second if grips.has_second else from + grips.direction(kind) * 2.0
		var hand_world: Vector3 = space * other.at
		var spot: Vector3 = Geometry3D.get_closest_point_to_segment(hand_world, to_world * from, to_world * to)
		_gizmo.line(hand_world, spot, GOOD if part.gap <= fits.margin() else BAD)
		_gizmo.cross(spot, GOOD if part.gap <= fits.margin() else BAD, _camera)


## A figure mark in the Try tab: its point, pole and front (a sheath mark dimmer).
func _draw_mark(space: Transform3D, hand: GripMarks.Hand, is_hand: bool) -> void:
	var fade: float = 1.0 if is_hand else 0.6
	var at: Vector3 = space * hand.at
	_gizmo.cross(at, POINT_COLOUR * fade, _camera)
	_gizmo.line(space * (hand.at - hand.pole * POLE_LENGTH), space * (hand.at + hand.pole * POLE_LENGTH), POLE_COLOUR * fade)
	_gizmo.arrow(at, space * (hand.at + hand.front * FRONT_LENGTH), FRONT_COLOUR * fade, _camera)


## A weapon's grip marks: `to_world` is its scene's transform in the world;
## `active` (mark name to bool) picks the ones drawn full, the rest dim.
## The grip (white), its axis (blue) and front (orange) arrows, the part the
## other hand holds (green, from the grip or barrel back to the second
## point) and the sling point (violet).
func _draw_weapon_marks(to_world: Transform3D, grips: GripMarks.Grips, bright: bool, active: Callable = Callable()) -> void:
	if not grips.marked:
		return
	var fade: float = 1.0 if bright else 0.5
	var tint: Callable = func(name_: String, colour: Color) -> Color:
		if active.is_valid() and not active.call(name_):
			return DIM * fade
		return colour * fade
	var kind: String = grips.guessed_type()
	_gizmo.cross(to_world * grips.grip, tint.call(GripMarks.GRIP, POINT_COLOUR), _camera)
	if kind == GripMarks.ONE or not grips.has_second:
		_gizmo.arrow(to_world * grips.grip, to_world * (grips.grip + grips.axis * WEAPON_ARROW), tint.call(GripMarks.GRIP, POLE_COLOUR), _camera)
	_gizmo.arrow(to_world * grips.grip, to_world * (grips.grip + grips.front * WEAPON_ARROW), tint.call(GripMarks.GRIP, FRONT_COLOUR), _camera)
	if grips.has_second:
		var from: Vector3 = grips.held_from(kind)
		_gizmo.line(to_world * from, to_world * grips.second, tint.call(GripMarks.SECOND, GOOD))
		_gizmo.cross(to_world * grips.second, tint.call(GripMarks.SECOND, GOOD), _camera)
	if grips.has_barrel:
		_gizmo.cross(to_world * grips.barrel, tint.call(GripMarks.BARREL, GOOD), _camera)
	if grips.has_sling:
		_gizmo.cross(to_world * grips.sling, tint.call(GripMarks.SLING, Color(0.9, 0.5, 1.0)), _camera)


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
	var tab_row: HBoxContainer = HBoxContainer.new()
	left.add_child(tab_row)
	for i: int in TAB_NAMES.size():
		var button: Button = UiStyle.button(TAB_NAMES[i], "Tab%s" % TAB_NAMES[i])
		button.toggle_mode = true
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var index: int = i
		button.pressed.connect(func() -> void: pick_tab(index))
		tab_row.add_child(button)
		_tab_buttons.append(button)
		var box: VBoxContainer = VBoxContainer.new()
		box.size_flags_vertical = Control.SIZE_EXPAND_FILL
		left.add_child(box)
		_tab_boxes.append(box)
	_build_figure_tab(_tab_boxes[Tab.FIGURE])
	_build_weapon_tab(_tab_boxes[Tab.WEAPON])
	_build_try_tab(_tab_boxes[Tab.TRY])
	_status = UiStyle.rich(14)
	left.add_child(_status)
	left.add_child(UiStyle.label("Right drag turns, middle drag pans, wheel zooms. Click the model to put the picked mark there; drag a square to aim. Ctrl+Z / Ctrl+Y.", 12, UiStyle.DIM_COLOUR))

	var right: VBoxContainer = _side_panel(layer, false)
	_fields_title = UiStyle.rich(15)
	right.add_child(_fields_title)
	_fields = GridContainer.new()
	_fields.columns = 4
	right.add_child(_fields)
	_parts_box = VBoxContainer.new()
	right.add_child(_parts_box)
	_picked_box = VBoxContainer.new()
	right.add_child(_picked_box)
	_picked_title = UiStyle.rich(14)
	_picked_box.add_child(_picked_title)
	var pins: HFlowContainer = HFlowContainer.new()
	_pin_row = pins
	_picked_box.add_child(pins)
	for entry: Array in [["Pin pose to item", "pins", false], ["Pin pose to kind", "pins", true], ["Cannot hold item", "cannot", false], ["Cannot hold kind", "cannot", true]]:
		var button: Button = UiStyle.button(entry[0], "%s%s" % [entry[1], "Kind" if entry[2] else "Item"])
		button.toggle_mode = true
		var list_name: String = entry[1]
		var by_kind: bool = entry[2]
		button.pressed.connect(func() -> void: toggle_listed(list_name, by_kind))
		pins.add_child(button)
		_pin_buttons.append(button)
	var stance_row: HBoxContainer = HBoxContainer.new()
	_picked_box.add_child(stance_row)
	stance_row.add_child(_tag("Stance pin"))
	_stance_pin_pick = _option(stance_row, "StancePin")
	_stance_pin_pick.add_item("none")
	for stance: String in StanceChoice.STANCES:
		_stance_pin_pick.add_item(stance)
	_stance_pin_pick.item_selected.connect(func(index: int) -> void: set_stance_pin(StanceChoice.STANCES[index - 1] if index > 0 else ""))
	var nudge_grid: GridContainer = GridContainer.new()
	nudge_grid.columns = 4
	_picked_box.add_child(nudge_grid)
	for row: Array in [["Nudge", -1.0, 1.0, 0.005], ["Turn", -180.0, 180.0, 1.0]]:
		nudge_grid.add_child(_tag(row[0]))
		for axis: int in 3:
			_nudge_edits.append(_spin(nudge_grid, row[1], row[2], 0.0001, _on_nudge, row[3]))
	var reset_nudge: Button = UiStyle.button("Clear nudge", "ClearNudge")
	reset_nudge.pressed.connect(func() -> void: set_nudge(null))
	_picked_box.add_child(reset_nudge)
	var missing_row: HBoxContainer = HBoxContainer.new()
	right.add_child(missing_row)
	var missing_title: Label = UiStyle.label("Missing", 14, UiStyle.DIM_COLOUR)
	missing_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missing_row.add_child(missing_title)
	var copy_list: Button = UiStyle.button("Copy list", "CopyMissing")
	copy_list.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(_missing_text)
		_status.text = "Missing list copied."
	)
	missing_row.add_child(copy_list)
	var missing_scroll: ScrollContainer = ScrollContainer.new()
	missing_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	missing_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	missing_scroll.custom_minimum_size = Vector2(0, 160)
	right.add_child(missing_scroll)
	_missing_box = VBoxContainer.new()
	_missing_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	missing_scroll.add_child(_missing_box)


func _build_figure_tab(box: VBoxContainer) -> void:
	box.add_child(UiStyle.label("Figure pose", 14, UiStyle.DIM_COLOUR))
	_figure_pick = _option(box, "FigurePick")
	for entry: Dictionary in _figures:
		_figure_pick.add_item(String(entry["key"]) + (" (rigged)" if entry.get("rig", false) else ""))
	_figure_pick.item_selected.connect(pick_figure)
	box.add_child(UiStyle.label("Mark", 14, UiStyle.DIM_COLOUR))
	_mark_pick = _option(box, "MarkPick")
	for name_: String in MARK_NAMES:
		_mark_pick.add_item(MARK_NAMES[name_])
	_mark_pick.item_selected.connect(func(index: int) -> void:
		figure_mark = _mark_names.keys()[index]
		_fill_panels()
	)
	_mark_kind = _kind_pick(box, "MarkKind")
	var main_row: HBoxContainer = HBoxContainer.new()
	_main_row = main_row
	box.add_child(main_row)
	main_row.add_child(_tag("Main hand"))
	_main_pick = _option(main_row, "MainPick")
	for text: String in ["right (default)", "Right hand", "Left hand"]:
		_main_pick.add_item(text)
	_main_pick.item_selected.connect(func(index: int) -> void: set_main_hand(["", GripMarks.RIGHT_HAND, GripMarks.LEFT_HAND][index]))
	var buttons: HFlowContainer = HFlowContainer.new()
	box.add_child(buttons)
	for entry: Array in [["Mirror from other side", "MirrorButton", mirror_mark], ["Undo", "UndoButton", undo], ["Redo", "RedoButton", redo]]:
		var button: Button = UiStyle.button(entry[0], entry[1])
		button.pressed.connect(entry[2])
		buttons.add_child(button)
	var copy_row: HBoxContainer = HBoxContainer.new()
	_copy_row = copy_row
	box.add_child(copy_row)
	var copy_button: Button = UiStyle.button("Copy marks to", "CopyButton")
	copy_row.add_child(copy_button)
	_copy_pick = _option(copy_row, "CopyPick")
	for entry: Dictionary in _figures:
		_copy_pick.add_item(String(entry["key"]))
	copy_button.pressed.connect(func() -> void:
		if _copy_pick.selected >= 0:
			copy_marks_to(String(_figures[_copy_pick.selected]["key"]))
	)
	var size_row: HBoxContainer = HBoxContainer.new()
	box.add_child(size_row)
	size_row.add_child(_tag("Figure size"))
	_size_edit = _spin(size_row, 0.3, 3.0, 0.001, set_figure_size, 0.01)
	size_row.add_child(_tag("height"))
	_lift_edit = _spin(size_row, -1.0, 1.0, 0.001, set_figure_lift, 0.01)


func _build_weapon_tab(box: VBoxContainer) -> void:
	box.add_child(UiStyle.label("Weapon", 14, UiStyle.DIM_COLOUR))
	_weapon_pick = _option(box, "WeaponPick")
	for key: String in _weapons:
		_weapon_pick.add_item(_weapon_name(key))
	_weapon_pick.item_selected.connect(func(index: int) -> void: pick_weapon(_weapons[index]))
	box.add_child(UiStyle.label("Mark", 14, UiStyle.DIM_COLOUR))
	_weapon_mark_pick = _option(box, "WeaponMarkPick")
	for name_: String in WEAPON_MARK_NAMES:
		_weapon_mark_pick.add_item(WEAPON_MARK_NAMES[name_])
	_weapon_mark_pick.item_selected.connect(func(index: int) -> void:
		weapon_mark = WEAPON_MARK_NAMES.keys()[index]
		_fill_panels()
	)
	_weapon_kind = _kind_pick(box, "WeaponKind")
	var type_row: HBoxContainer = HBoxContainer.new()
	box.add_child(type_row)
	type_row.add_child(_tag("Type"))
	_weapon_type = _option(type_row, "WeaponType")
	for type: String in TYPE_NAMES:
		_weapon_type.add_item(TYPE_NAMES[type])
	_weapon_type.item_selected.connect(func(index: int) -> void: set_weapon_type(TYPE_NAMES.keys()[index]))
	var size_row: HBoxContainer = HBoxContainer.new()
	box.add_child(size_row)
	size_row.add_child(_tag("True size"))
	_weapon_size = _spin(size_row, 0.05, 5.0, 0.001, set_weapon_size, 0.01)
	for entry: Array in [["main_pose", "Main hand pose"], ["support_pose", "Other hand pose"]]:
		var pose_row: HBoxContainer = HBoxContainer.new()
		box.add_child(pose_row)
		pose_row.add_child(_tag(entry[1]))
		var pick: OptionButton = _option(pose_row, "HandPose_%s" % entry[0])
		pick.add_item("by kind")
		for pose: String in RigPosing.HAND_POSES:
			pick.add_item(pose)
		var grip: String = entry[0]
		pick.item_selected.connect(func(index: int) -> void: set_hand_pose(grip, RigPosing.HAND_POSES[index - 1] if index > 0 else ""))
		_hand_pose_picks[grip] = pick
	var buttons: HFlowContainer = HFlowContainer.new()
	box.add_child(buttons)
	for entry: Array in [["Undo", "WeaponUndo", undo], ["Redo", "WeaponRedo", redo]]:
		var button: Button = UiStyle.button(entry[0], entry[1])
		button.pressed.connect(entry[2])
		buttons.add_child(button)
	box.add_child(UiStyle.label("One-handed: the grip sits in the hand, its axis along the hand's vector, its front towards the hand's front. Two-handed: from the grip in one hand through the second point in the other. Two-handed ranged: the pistol grip in one hand, the barrel (back to front) through the other.", 12, UiStyle.DIM_COLOUR))


func _build_try_tab(box: VBoxContainer) -> void:
	box.add_child(UiStyle.label("Unit", 14, UiStyle.DIM_COLOUR))
	_unit_pick = _option(box, "UnitPick")
	for id: StringName in _unit_ids():
		var unit: Unit = units.get_unit(id)
		_unit_pick.add_item(unit.name if unit != null else String(id))
		_unit_pick.set_item_metadata(_unit_pick.item_count - 1, id)
	_unit_pick.item_selected.connect(func(index: int) -> void: pick_unit(_unit_pick.get_item_metadata(index)))
	box.add_child(UiStyle.label("Pose", 14, UiStyle.DIM_COLOUR))
	_pose_pick = _option(box, "PosePick")
	_pose_pick.item_selected.connect(func(index: int) -> void:
		pose_path = _pose_paths[index]
		_rebuild()
	)
	var drawn_row: HBoxContainer = HBoxContainer.new()
	box.add_child(drawn_row)
	_ranged_button = UiStyle.button("Ranged drawn", "RangedDrawn")
	_melee_button = UiStyle.button("Melee drawn", "MeleeDrawn")
	for entry: Array in [[_ranged_button, false], [_melee_button, true]]:
		var button: Button = entry[0]
		var on: bool = entry[1]
		button.toggle_mode = true
		button.pressed.connect(func() -> void: draw_melee(on))
		drawn_row.add_child(button)
	box.add_child(UiStyle.label("Loadout of a warband model", 14, UiStyle.DIM_COLOUR))
	_warband_pick = _option(box, "WarbandPick")
	_fill_warband_models()
	_warband_pick.item_selected.connect(func(index: int) -> void:
		if index > 0:
			var entry: Warband.Entry = _warband_models[index - 1]
			unit_id = entry.unit_id
			item_ids = entry.items.duplicate()
			pose_path = BEST_POSE
			_rebuild()
	)
	box.add_child(UiStyle.label("Items", 14, UiStyle.DIM_COLOUR))
	var item_scroll: ScrollContainer = ScrollContainer.new()
	item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	item_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	item_scroll.custom_minimum_size = Vector2(0, 160)
	box.add_child(item_scroll)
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
	var margin_row: HBoxContainer = HBoxContainer.new()
	box.add_child(margin_row)
	margin_row.add_child(_tag("Margin (inches)"))
	_margin_edit = _spin(margin_row, 0.0, 2.0, 0.01, set_margin, 0.05)
	var reload: Button = UiStyle.button("Reload stance library", "ReloadStances")
	reload.pressed.connect(reload_stances)
	box.add_child(reload)


func _kind_pick(box: VBoxContainer, node_name: String) -> OptionButton:
	var option: OptionButton = _option(box, node_name)
	option.add_item("not marked")
	option.add_item("marked")
	option.item_selected.connect(func(index: int) -> void: set_mark_kind([NONE, MARKED][index]))
	return option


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
			if _unit_ids().has(warband.entries[i].unit_id):
				_warband_models.append(warband.entries[i])
				_warband_pick.add_item("%s: %s" % [warband.name, warband.entry_text(i, rules.units, rules.items)])


func _item_name(id: StringName) -> String:
	var item: Weapon = catalog.get_item(id)
	return item.name if item != null else String(id)


## A weapon's marks key with the names of the items using its mesh.
func _weapon_name(key: String) -> String:
	var names: PackedStringArray = PackedStringArray()
	for id: StringName in library.item_ids():
		if library.weapon_key(id) == key:
			names.append(_item_name(id))
	return "%s (%s)" % [key, ", ".join(names)]


# --- Filling the panels -------------------------------------------------------


func _fill_panels() -> void:
	_filling = true
	for i: int in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab)
		_tab_boxes[i].visible = i == tab
	match tab:
		Tab.FIGURE:
			if _figures.is_empty():
				_filling = false
				return
			_figure_pick.select(figure_index)
			var rigged: bool = _is_rig()
			var names: Dictionary[String, String] = SOCKET_NAMES if rigged else MARK_NAMES
			if names != _mark_names:
				_mark_names = names
				_mark_pick.clear()
				for name_: String in names:
					_mark_pick.add_item(names[name_])
			if not names.has(figure_mark):
				figure_mark = names.keys()[0]
			_mark_pick.select(names.keys().find(figure_mark))
			_mark_kind.set_item_text(0, "standard (from the bone)" if rigged else "not marked")
			_mark_kind.set_item_text(1, "set" if rigged else "marked")
			_mark_kind.select([NONE, MARKED].find(_mark_kind_now()))
			_main_row.visible = not rigged
			_copy_row.visible = not rigged
			_main_pick.select(["", GripMarks.RIGHT_HAND, GripMarks.LEFT_HAND].find(fits.main_hand(_figure_key())))
			_size_edit.set_value_no_signal(fits.rig_size(_figure_key()) if rigged else fits.size(_figure_key()))
			_lift_edit.set_value_no_signal(fits.rig_lift(_figure_key()) if rigged else fits.lift(_figure_key()))
		Tab.WEAPON:
			if _weapons.is_empty():
				_filling = false
				return
			_weapon_pick.select(_weapons.find(weapon))
			_weapon_mark_pick.select(WEAPON_MARK_NAMES.keys().find(weapon_mark))
			_weapon_kind.select([NONE, MARKED].find(_mark_kind_now()))
			_weapon_type.select(maxi(TYPE_NAMES.keys().find(fits.grips(weapon).type), 0))
			_weapon_size.set_value_no_signal(fits.grips(weapon).size)
			for grip: String in _hand_pose_picks:
				_hand_pose_picks[grip].select(RigPosing.HAND_POSES.find(fits.hand_pose(weapon, grip)) + 1)
		Tab.TRY:
			_fill_try()
	if tab != Tab.TRY:
		_parts_box.visible = false
		_picked_box.visible = false
	_fill_fields()
	_filling = false


## The picked mark's number fields (Figure and Weapon tabs).
func _fill_fields() -> void:
	var was_filling: bool = _filling
	_filling = true
	var points: Array[Array] = []
	if tab != Tab.TRY:
		points = _points()
	var ids: Array[String] = []
	for point: Array in points:
		ids.append(point[0])
	if ids != _field_ids:
		for child: Node in _fields.get_children():
			_fields.remove_child(child)
			child.queue_free()
		_field_edits.clear()
		_field_ids = ids
		for point: Array in points:
			_fields.add_child(_tag(point[1]))
			for axis: int in 3:
				_field_edits.append(_spin(_fields, -10.0, 10.0, 0.0001, _on_fields, 0.005))
	for i: int in points.size():
		var value: Vector3 = points[i][2]
		for axis: int in 3:
			_field_edits[i * 3 + axis].set_value_no_signal(snappedf(value[axis], 0.0001))
	match tab:
		Tab.FIGURE when _is_rig():
			var standard: PackedStringArray = PackedStringArray()
			if view != null and view.rig != null:
				for name_: String in view.rig.standard_sockets:
					standard.append(SOCKET_NAMES[name_].to_lower())
			var still: String = ""
			if not standard.is_empty():
				still = "\n[color=#%s]Still standard (from the bone): %s.[/color]" % [UiStyle.DIM_COLOUR.to_html(false), ", ".join(standard)]
			var state: String = "set" if _mark_kind_now() == MARKED else "standard"
			_fields_title.text = "[b]%s[/b] (rigged): %s, %s%s" % [_figure_key(), SOCKET_NAMES.get(figure_mark, figure_mark), state, still]
		Tab.FIGURE:
			var note: String = ""
			if not fits.has_figure(_figure_key()):
				note = "\n[color=#%s]No marks saved: the 020 markers stand in (dim). Place a mark to start.[/color]" % UiStyle.BAD_COLOUR.to_html(false)
			_fields_title.text = "[b]%s[/b]: %s%s" % [_figure_key(), MARK_NAMES.get(figure_mark, figure_mark), note]
		Tab.WEAPON:
			_fields_title.text = "[b]%s[/b]: %s" % [weapon, WEAPON_MARK_NAMES.get(weapon_mark, weapon_mark)]
		Tab.TRY:
			_fields_title.text = "[b]Try[/b]: %s" % (view.key if view != null else "no figure for this unit")
	_filling = was_filling


func _on_fields(_value: float) -> void:
	_begin_change()
	for i: int in _field_ids.size():
		_set_point(_field_ids[i], Vector3(_field_edits[i * 3].value, _field_edits[i * 3 + 1].value, _field_edits[i * 3 + 2].value))
	_commit()


func _fill_try() -> void:
	var unit_ids: Array[StringName] = _unit_ids()
	_unit_pick.select(unit_ids.find(unit_id))
	_pose_pick.clear()
	_pose_paths = [BEST_POSE]
	var best: String = "rigged" if view != null and view.rig != null else "best fit"
	_pose_pick.add_item("%s (%s)" % [best, view.key] if view != null and pose_path == BEST_POSE else best)
	for path: String in library.pose_paths(unit_id, item_ids):
		_pose_paths.append(path)
		_pose_pick.add_item(FigureLibrary.key_of(path))
	_pose_pick.select(maxi(_pose_paths.find(pose_path), 0))
	_ranged_button.set_pressed_no_signal(not melee)
	_melee_button.set_pressed_no_signal(melee)
	for id: StringName in _item_checks:
		_item_checks[id].set_pressed_no_signal(item_ids.has(id))
	_margin_edit.set_value_no_signal(fits.margin())
	for child: Node in _parts_box.get_children():
		_parts_box.remove_child(child)
		child.queue_free()
	_parts_box.visible = true
	if view != null:
		for part: FigureView.Part in view.parts:
			var gap: String = ""
			if part.gap >= 0.0:
				gap = ", gap %.2f\"" % part.gap
			var text: String = "%s: %s%s%s" % [_item_name(part.id), part.slot, gap, ", nudged" if part.nudged else ""]
			var button: Button = UiStyle.button(text, "Part_%s" % part.id)
			button.clip_text = true
			button.toggle_mode = true
			button.set_pressed_no_signal(part.id == picked)
			button.alignment = HORIZONTAL_ALIGNMENT_LEFT
			if part.gap >= 0.0:
				button.add_theme_color_override("font_color", GOOD if part.gap <= fits.margin() else BAD)
			var id: StringName = part.id
			button.pressed.connect(func() -> void: pick_item(id))
			_parts_box.add_child(button)
		if view.rig != null:
			_fill_rig_lines()
		for index: int in (view.fit.unheld if view.fit != null else {}):
			var gap: float = view.fit.unheld[index]
			var why: String = "marked cannot hold" if gap == -2.0 else ("a hand is not marked" if gap == -1.0 else "gap %.2f\"" % gap)
			_parts_box.add_child(UiStyle.label("Not held here: %s (%s)" % [_item_name(_loadout_item(index)), why], 13, BAD))
	var part: FigureView.Part = _part()
	_picked_box.visible = part != null
	if part != null and view != null:
		var nudge_note: String = "\n[color=#%s]A nudge is in use.[/color]" % UiStyle.BAD_COLOUR.to_html(false) if part.nudged else ""
		_picked_title.text = "[b]%s[/b] (%s) on %s%s" % [_item_name(part.id), part.kind, view.key, nudge_note]
		_pin_row.visible = view.rig == null
		_stance_pin_pick.get_parent().visible = view.rig != null
		_stance_pin_pick.select(StanceChoice.STANCES.find(String(fits.stance_pins().get(String(part.id), ""))) + 1)
		var states: Array[bool] = [
			fits.listed(view.key, "pins").has(String(part.id)), fits.listed(view.key, "pins").has(part.kind),
			fits.listed(view.key, "cannot").has(String(part.id)), fits.listed(view.key, "cannot").has(part.kind),
		]
		for i: int in _pin_buttons.size():
			_pin_buttons[i].set_pressed_no_signal(states[i])
		var nudge: Variant = fits.nudge(view.key, part.id)
		var fit: Dictionary = FigureFits.to_fit(nudge if nudge is Transform3D else Transform3D.IDENTITY)
		var values: Array = (fit["position"] as Array) + (fit["rotation"] as Array)
		for i: int in _nudge_edits.size():
			_nudge_edits[i].set_value_no_signal(float(values[i]))


## A rigged figure's lines in the Try tab: its stance, the off hand's reach
## error, the hand poses, what could not be held and why, the sockets still
## standard, and how long posing took.
func _fill_rig_lines() -> void:
	var rig: RiggedFigure.Pose = view.rig
	var lines: Array[Array] = []
	var stance: String = "Stance: %s (%s drawn)" % [rig.stance, "melee" if rig.melee_drawn else "ranged"]
	if not rig.stance_found:
		stance += ", not in the library: rest pose"
	lines.append([stance, UiStyle.GOLD_COLOUR if rig.stance_found else BAD])
	if rig.reach_error >= 0.0:
		lines.append(["Off hand reach error: %.3f\" (margin %.2f\")" % [rig.reach_error, fits.margin()], GOOD])
		lines.append(["Reach %.0f%% of the arm, %.0f%% after the shoulder turned %.0f° forward, %.0f° up" % [
			rig.reach_fraction_before * 100.0, rig.reach_fraction * 100.0, rig.shoulder_turn.x, rig.shoulder_turn.y], UiStyle.DIM_COLOUR])
	else:
		lines.append(["Off hand: no reach needed", UiStyle.DIM_COLOUR])
	lines.append(["Right hand: %s; left hand: %s" % [
		_hand_text(rig, RigPosing.RIGHT), _hand_text(rig, RigPosing.LEFT)], UiStyle.DIM_COLOUR])
	for index: int in rig.fallbacks:
		lines.append(["%s: %s" % [_item_name(_loadout_item(index)), rig.fallbacks[index]], BAD])
	if not rig.standard_sockets.is_empty():
		lines.append(["Standard sockets: %s" % ", ".join(PackedStringArray(rig.standard_sockets)), UiStyle.DIM_COLOUR])
	lines.append(["Posed in %.1f ms" % rig.milliseconds, UiStyle.DIM_COLOUR])
	for line: Array in lines:
		_parts_box.add_child(UiStyle.label(line[0], 13, line[1]))


func _hand_text(rig: RiggedFigure.Pose, side: String) -> String:
	var pose: String = rig.hand_poses.get(side, "")
	if pose == "":
		return "empty"
	return pose if RigPosing.has_fingers(_skeleton()) else pose + " (no finger bones)"


## The id of the `index`-th item of the loadout that has a mesh (the
## fitting's indices).
func _loadout_item(index: int) -> StringName:
	var count: int = 0
	for id: StringName in item_ids:
		if catalog.get_item(id) == null or library.item_path(id) == "":
			continue
		if count == index:
			return id
		count += 1
	return &""


func _on_nudge(_value: float) -> void:
	var v: Array[float] = []
	for edit: SpinBox in _nudge_edits:
		v.append(edit.value)
	set_nudge(FigureFits.from_fit({"position": [v[0], v[1], v[2]], "rotation": [v[3], v[4], v[5]]}))


# --- The Missing list ----------------------------------------------------------


## Poses with a hand not marked, weapons with no grip marks, and per unit
## the two-handed weapons no pose can hold (with the smallest gap): the
## models to ask for. Each entry opens where it can be fixed.
func _fill_missing() -> void:
	for child: Node in _missing_box.get_children():
		_missing_box.remove_child(child)
		child.queue_free()
	var lines: Array[String] = []
	var add: Callable = func(text: String, action: Callable) -> void:
		var button: Button = UiStyle.button(text, "Missing%d" % _missing_box.get_child_count())
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.clip_text = true
		button.tooltip_text = text
		button.add_theme_font_size_override("font_size", 13)
		button.custom_minimum_size = Vector2(0, 26)
		button.pressed.connect(action)
		_missing_box.add_child(button)
		lines.append("- " + text)
	var heading: Callable = func(text: String) -> void:
		_missing_box.add_child(UiStyle.label(text, 13, UiStyle.GOLD_COLOUR))
		lines.append(text)
	heading.call("Hands not marked")
	for i: int in _figures.size():
		if _figures[i].get("rig", false):
			continue
		var key: String = String(_figures[i]["key"])
		var missing: PackedStringArray = PackedStringArray()
		if not fits.has_figure(key):
			missing.append("no marks yet")
		else:
			for hand: String in GripMarks.HANDS:
				if fits.mark(key, hand) == null:
					missing.append(MARK_NAMES[hand].to_lower())
		if not missing.is_empty():
			var index: int = i
			add.call("%s: %s" % [key, ", ".join(missing)], func() -> void:
				figure_index = index
				pick_tab(Tab.FIGURE)
			)
	heading.call("Weapons without grip marks")
	for key: String in _weapons:
		if not fits.has_grips(key):
			var weapon_key: String = key
			add.call(_weapon_name(key), func() -> void:
				weapon = weapon_key
				pick_tab(Tab.WEAPON)
			)
	heading.call("Rigged figures: loadouts that cannot be held")
	for request: Dictionary in rig_problems():
		var ids: Array[StringName] = request["items"]
		var unit: StringName = request["unit"]
		var drawn_melee: bool = request["melee"]
		add.call(request["text"], func() -> void: open_try(unit, ids, drawn_melee))
	heading.call("Models to request: two-handed weapons no pose can hold")
	for request: Dictionary in models_to_request():
		var ids: Array[StringName] = request["items"]
		var unit: StringName = request["unit"]
		var drawn_melee: bool = request["melee"]
		add.call(request["text"], func() -> void: open_try(unit, ids, drawn_melee))
	_missing_text = "\n".join(PackedStringArray(lines))


## Every warband model with a rig whose loadout, in either drawn set, the
## rig cannot hold as it is (a weapon slung or held in one hand, a stance
## missing from the library): {"unit", "items", "melee", "text"}.
func rig_problems() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	for entry: Warband.Entry in _warband_models:
		var path: String = library.rig_path(entry.unit_id, entry.items)
		var unit: Unit = units.get_unit(entry.unit_id)
		if path == "" or unit == null:
			continue
		var skeleton: Skeleton3D = _check_skeleton(path)
		if skeleton == null:
			continue
		var model: ModelState = ModelState.new(1, 0, Vector3.ZERO, unit.base_mm)
		model.unit = unit
		for id: StringName in entry.items:
			var item: Weapon = catalog.get_item(id)
			if item != null and item.is_equipment():
				model.equipment.append(id)
			else:
				model.weapons.append(id)
		for drawn_melee: bool in [false, true]:
			var pose: RiggedFigure.Pose = RiggedFigure.check(
				skeleton, FigureLibrary.key_of(path), model, catalog, library, fits, drawn_melee)
			var reasons: PackedStringArray = PackedStringArray()
			if not pose.stance_found:
				reasons.append("stance %s not in the library" % pose.stance)
			var gear: RiggedFigure.Loadout = RiggedFigure.loadout(model, catalog, library, fits)
			for index: int in pose.fallbacks:
				reasons.append("%s: %s" % [gear.items[index].name, pose.fallbacks[index]])
			var text: String = "%s (%s drawn): %s" % [unit.name, "melee" if drawn_melee else "ranged", "; ".join(reasons)]
			if reasons.is_empty() or seen.has(text):
				continue
			seen[text] = true
			var ids: Array[StringName] = model.weapons + model.equipment
			result.append({"unit": unit.id, "items": ids, "melee": drawn_melee, "text": text})
	return result


## A rig's skeleton kept off the tree for rig_problems(), or null.
func _check_skeleton(path: String) -> Skeleton3D:
	if not _check_rigs.has(path):
		var scene: PackedScene = load(path) as PackedScene
		var body: Node3D = scene.instantiate() as Node3D if scene != null else null
		if body == null:
			return null
		_check_rigs[path] = body
	return RigPosing.skeleton_of(_check_rigs[path])


## Per unit (and machine armour group), each two-handed weapon it can carry
## that none of its poses holds: {"unit", "items" (the loadout to try),
## "melee", "text"}.
func models_to_request() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var groups: Dictionary = {}
	for entry: Dictionary in _figures:
		if entry.get("rig", false):
			continue
		groups.get_or_add("%s|%s" % [entry["unit"], entry["with"]], []).append(entry)
	for group_key: String in groups:
		var entries: Array = groups[group_key]
		var unit: Unit = units.get_unit(StringName(entries[0]["unit"]))
		if unit == null:
			continue
		var with_ids: Array[StringName] = _with_items(entries[0])
		var keys: Array[String] = []
		var all_marks: Array[Dictionary] = []
		for entry: Dictionary in entries:
			keys.append(String(entry["key"]))
			all_marks.append(FigureView.marks_of(fits, keys[-1], String(entry["path"])))
		for id: StringName in library.item_ids():
			var item: Weapon = catalog.get_item(id)
			if item == null or item.hands != 2 or item.is_equipment() or library.carried_on_hip(id) or not _can_carry(unit, item, with_ids):
				continue
			var kind: String = FigureChoice.kind_of(item, library.item_kind(id))
			var items: Array[Weapon] = [item]
			var grips: Array[GripMarks.Grips] = [fits.grips(library.weapon_key(id))]
			var best: float = INF
			var best_pose: String = ""
			var held: bool = false
			for i: int in keys.size():
				var fitted: GripFitting.Result = GripFitting.fit(fits, keys[i], all_marks[i], items, [kind], grips, item.has_kind(Weapon.Kind.MELEE) and not item.has_kind(Weapon.Kind.RANGED))
				if not fitted.unheld.has(0):
					held = true
					break
				if fitted.unheld[0] >= 0.0 and fitted.unheld[0] < best:
					best = fitted.unheld[0]
					best_pose = keys[i]
			if held:
				continue
			var name_: String = unit.name + (" (%s)" % _item_name(with_ids[0]) if not with_ids.is_empty() else "")
			var gap: String = "gap %.2f\" at best (%s)" % [best, best_pose] if best_pose != "" else "no pose has both hands marked"
			var ids: Array[StringName] = with_ids.duplicate()
			ids.append(id)
			result.append({
				"unit": unit.id, "items": ids, "melee": item.has_kind(Weapon.Kind.MELEE) and not item.has_kind(Weapon.Kind.RANGED),
				"text": "%s: %s, %s" % [name_, _item_name(id), gap],
			})
	return result


## Whether the unit's equipment rules let it take `item` (beside `with_ids`).
func _can_carry(unit: Unit, item: Weapon, with_ids: Array[StringName]) -> bool:
	var carried: Array[Weapon] = [item]
	for id: StringName in with_ids:
		if catalog.get_item(id) != null:
			carried.append(catalog.get_item(id))
	var context: LoadoutRule.Context = LoadoutRule.Context.new(unit, carried, catalog, {})
	return LoadoutRule.first_error(item.restrictions, context, item) == "" and LoadoutRule.first_error(unit.equipment_rules, context, item) == ""


func back_to_start() -> void:
	var tree: SceneTree = get_tree()
	var start: Node = load(START_SCENE).instantiate()
	tree.root.add_child(start)
	tree.current_scene = start
	queue_free()

class_name FittingRoom
extends Node3D
## Brief 020e: the fitting room, opened from the start screen. The owner
## poses each rigged model by hand, one pose per PoseCategory the model can
## carry, and sets each category's shared hand markers and where each weapon
## sits on them. Drawing only: the rules never read any of it.
##
## Pose mode: the weapon (click it, or its handle) is moved and turned where
## the figure holds it; the hands stay attached to its marker points
## (ArmIK.attach()), the arms following. A hand turns about its grip; moving
## a hand that holds the weapon moves the weapon. Handles on the elbows (the
## way the elbow points), shoulders, waist, chest and head, and a held shield.
## The category's marker points can be moved here too, on the figure (the
## same shared markers): the weapon stays, the hand goes to the new point.
## A held shield is moved and turned where it sits on the left forearm (each
## model, each pose; it follows the forearm). A hand's handle is at its
## wrist; the markers are diamonds; the tick boxes hide groups of handles.
## Markers mode also has the shields (category "Shield": the one point that
## sits on the forearm) and, for two-handed ranged, the bayonet, placed once
## on the category's frame for every such weapon. Hands stay as sculpted.
## Markers mode: the category's weapons together (the picked one solid, the
## others as ghosts: click one to pick it), the two marker points and the
## weapon moved onto them.
##
## A picked handle shows Blender's tool for the mode picked with the Move,
## Rotate and Scale buttons: arrows to move along, rings to turn about, a
## square to scale by; dragging the handle itself moves, turns or scales
## freely. An elbow turned swings the forearm (and what its hand holds). An
## upper arm's handle turns it about its own length only (a twist the arm's
## solving left in it), its elbow and hand kept. Keys as Blender:
## G move, R rotate, X Y Z lock an axis (again: its local axis), click or
## Enter confirms, right click or Esc cancels. Ctrl+Z, Ctrl+Shift+Z (Ctrl+Y):
## undo, redo. Middle drag (or right drag) orbits, Shift+middle drag pans,
## the wheel zooms; numpad 1, 3, 7 look from the front, side and top. The
## white ring turns about the line of sight; the white square (or S) scales
## the weapon: in Markers mode its fit (every model), in Pose mode the size
## of this model's weapons in this category (the pose's "scale"). Every
## confirmed change is saved at once.

const START_SCENE: String = "res://game/screens/start_screen.tscn"
const POSE: String = "pose"
const MARKERS: String = "markers"
## The model's base pose: the stance its legs always show (FigureFits.base_record()).
const BASE: String = "base"

## Handles.
const WEAPON: String = "Weapon"
const OFF: String = "Left weapon"
const HAND_R: String = "Right hand"
const HAND_L: String = "Left hand"
const ELBOW_R: String = "Right elbow"
const ELBOW_L: String = "Left elbow"
## The upper arms' twist (about their own length).
const UPPER_R: String = "Right upper arm"
const UPPER_L: String = "Left upper arm"
const SHOULDER_R: String = "Right shoulder"
const SHOULDER_L: String = "Left shoulder"
const WAIST: String = "Waist"
const CHEST: String = "Chest"
const HEAD: String = "Head"
const SHIELD: String = "Shield"
const MARKER_R: String = "Right marker"
const MARKER_L: String = "Left marker"
const HIPS: String = "Hips"
const THIGH_R: String = "Right thigh"
const THIGH_L: String = "Left thigh"
const KNEE_R: String = "Right knee"
const KNEE_L: String = "Left knee"
const FOOT_R: String = "Right foot"
const FOOT_L: String = "Left foot"
## The leg handles (Base pose mode) and the bones they turn.
const LEG_BONES: Dictionary[String, String] = {
	THIGH_R: "RightUpperLeg", THIGH_L: "LeftUpperLeg", KNEE_R: "RightLowerLeg",
	KNEE_L: "LeftLowerLeg", FOOT_R: "RightFoot", FOOT_L: "LeftFoot",
}
## An item riding on the category's weapon (a bayonet), Markers mode: this
## prefix and the item's id.
const RIDER: String = "Attach:"
## Groups of handles, each shown or hidden with a tick box.
const GROUPS: Dictionary[String, Array] = {
	"Arms": [HAND_R, HAND_L, ELBOW_R, ELBOW_L, UPPER_R, UPPER_L, SHOULDER_R, SHOULDER_L],
	"Body": [WAIST, CHEST, HEAD],
	"Weapons": [WEAPON, OFF, SHIELD],
	"Markers": [MARKER_R, MARKER_L],
	"Legs": [HIPS, THIGH_R, THIGH_L, KNEE_R, KNEE_L, FOOT_R, FOOT_L],
}
## Handles that only turn, and those that only move.
const TURN_ONLY: Array[String] = [WAIST, CHEST, HEAD, UPPER_R, UPPER_L, THIGH_R, THIGH_L, KNEE_R, KNEE_L, FOOT_R, FOOT_L]
## Handles that turn only about one axis of their own (the tool's Y).
const TWIST: Array[String] = [UPPER_R, UPPER_L]
const MOVE_ONLY: Array[String] = [MARKER_R, MARKER_L]
## The tool's modes (the buttons): what the tool shows and a handle does when dragged.
const TOOL_MODES: Dictionary[String, String] = {"G": "Move", "R": "Rotate", "S": "Scale"}

const RIGHT_COLOUR: Color = Color(1.0, 0.35, 0.3)
const LEFT_COLOUR: Color = Color(0.35, 0.9, 0.4)
const BODY_COLOUR: Color = Color(0.4, 0.75, 1.0)
const WEAPON_COLOUR: Color = Color(1.0, 0.6, 0.2)
const PICKED_COLOUR: Color = Color(1.0, 0.95, 0.4)
const GHOST_ALPHA: float = 0.22
## Where the bench (Markers mode) stands, inches.
const BENCH: Vector3 = Vector3(0, 1.0, 0)
## How far (inches) a hand may be off its marker and still count as on it.
const ON_MARKER: float = 0.05
## How far (pixels) the mouse goes with a handle held before it drags it.
const DRAG_PIXELS: float = 4.0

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
## The tool's axes: the handle's own (true) or the world's.
var local_axes: bool = false
## Moving the weapon (or left weapon) moves it alone: the hands stay where
## they are and the pose keeps the weapon's own offset from them.
var move_alone: bool = false
## Markers mode: the category's other weapons shown faintly too.
var show_others: bool = false
## Markers mode, one-handed: the weapons as held mirrored in the left hand,
## fitted apart (PoseCategory.left_fit()).
var mirrored: bool = false
## The tool's mode: "G" move, "R" rotate, "S" scale.
var tool_mode: String = "G"
var _tool_buttons: Dictionary[String, Button] = {}

var _units_shown: Array[StringName] = []
var _rig_key: String = ""
var _body: Node3D = null
var _skeleton: Skeleton3D = null
var _sockets: Dictionary[String, RigPosing.Socket] = {}
var _scale: float = 1.0
## Groups of handles hidden (GROUPS).
var _hidden: Array[String] = []
var _held: Node3D = null
var _bench: Node3D = null
## Pose mode: the category frame (skeleton space, at the item scale) and the
## left hand's one-handed item's frame; their item nodes.
var _main_frame: Transform3D = Transform3D.IDENTITY
var _off_frame: Transform3D = Transform3D.IDENTITY
var _main_node: Node3D = null
var _off_node: Node3D = null
var _shield_node: Node3D = null
## The held shield's frame (skeleton space) and the bayonet's node (Pose mode).
var _shield_frame: Transform3D = Transform3D.IDENTITY
var _rider_node: Node3D = null
var _alone_box: CheckBox = null
var _plain_library: FigureLibrary = null
## Clickable boxes (world AABBs): handle or weapon key to boxes.
var _boxes: Dictionary[String, Array] = {}

var _camera: Camera3D
var _yaw: float = 0.5
var _pitch: float = 0.15
var _distance: float = 4.0
var _focus: Vector3 = Vector3(0, 1.0, 0)
var _gizmo: FittingGizmo
var _orbiting: bool = false
var _panning: bool = false

## The transform under way ({} none): "handle", "how" (G or R), "axis"
## (Vector3, zero: free), "axis_key" (0..2 or -1) and "axis_local", "mouse"
## (start), "at" (the handle's start, world), "bones", "data", "main",
## "off" (the starts), "drag" (ends when the mouse button is let go).
var _tf: Dictionary = {}
## A handle pressed, not yet dragged: {"handle", "mouse"}.
var _press: Dictionary = {}
var _undo: Array[Dictionary] = []
var _redo: Array[Dictionary] = []
var _filling: bool = false

var _unit_pick: OptionButton
var _mode_buttons: Dictionary[String, Button] = {}
var _category_pick: OptionButton
var _item_pick: OptionButton
var _left_pick: OptionButton
var _weapon_pick: OptionButton
var _pose_size: SpinBox
var _weapon_size: SpinBox
var _mirror_check: CheckBox = null
var _pose_box: VBoxContainer
var _mirror_row: HBoxContainer
var _marker_box: VBoxContainer
var _base_box: VBoxContainer
var _category_tag: Label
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
	_build_world()
	_build_panels()
	pick_tool_mode(tool_mode)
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
	_look_at_figure()


func _look_at_figure() -> void:
	var height: float = RiggedFigure.height_for(units.get_unit(unit_id).base_mm) * fits.rig_size(_rig_key)
	_focus = Vector3(0, height * 0.6, 0)
	_distance = height * 2.6
	_place_camera()


## Shows the pose (from the fits) and the items again.
func _refresh() -> void:
	if _body != null:
		_body.visible = mode != MARKERS
	_bench.visible = mode == MARKERS
	if mode == POSE:
		_apply_pose()
		_build_held()
	elif mode == BASE:
		_apply_base()
		_clear_held()
	else:
		_build_bench()
	_fill_panels()


func _record() -> Dictionary:
	return fits.pose_record(_rig_key, category)


func _posed() -> bool:
	return fits.has_pose(_rig_key, category)


## Skeleton units per inch for the items.
func _k() -> float:
	return fits.item_scale(_rig_key) / _scale * _pose_scale()


## The pose's own size for its weapons (1: as fitted).
func _pose_scale() -> float:
	return float(_record().get("scale", 1.0))


## `frame` (of `cat`) at `k`, the right marker kept where it is.
func _rescale(frame: Transform3D, cat: String, k: float, record: Dictionary = {}) -> Transform3D:
	var anchor: Transform3D = PoseCategory.anchor_of(frame, fits, cat, record)
	var basis: Basis = anchor.basis * k
	return Transform3D(basis, anchor.origin - basis * Vector3(PoseCategory.points(fits, cat, record)[0]))


## The picked weapon's size against its 020c size (Markers mode).
func _fit_size() -> float:
	if weapon_key == "":
		return 1.0
	var g: GripMarks.Grips = fits.grips(weapon_key)
	return absf(_fit_of(weapon_key).basis.get_scale().x) / maxf(g.size, 0.000001)


## A weapon's fit as shown on the bench: as held, or mirrored in the left
## hand (`mirrored`).
func _fit_of(key: String) -> Transform3D:
	if mirrored:
		return PoseCategory.left_fit(fits, key, category, _mirror_axis(key))
	return PoseCategory.weapon_fit(fits, key, category)


## The key the bench's fit of `key` is kept under.
func _fit_key(key: String) -> String:
	return key + PoseCategory.MIRRORED if mirrored and not _mirror_axis(key).is_zero_approx() else key


func _mirror_axis(key: String) -> Vector3:
	var id: StringName = _item_of_key(key)
	return library.item_mirror_axis(id) if id != &"" else Vector3.RIGHT


## The base pose alone on the figure, no weapons (Base pose mode).
func _apply_base() -> void:
	if _skeleton != null:
		RiggedFigure.apply_pose(_skeleton, {}, fits.base_record(_rig_key))


func _clear_held() -> void:
	if _held == null:
		return
	for child: Node in _held.get_children():
		child.free()
	_main_node = null
	_off_node = null
	_shield_node = null
	_rider_node = null


## Keeps the figure as it is now as the model's own base pose: every bone's
## turn (the fingers' grip with them), the hips' height.
func _keep_base() -> void:
	var record: Dictionary = {"bones": {}}
	for bone: int in _skeleton.get_bone_count():
		var q: Quaternion = _skeleton.get_bone_pose_rotation(bone)
		record["bones"][_skeleton.get_bone_name(bone)] = [snappedf(q.x, 0.00001), snappedf(q.y, 0.00001), snappedf(q.z, 0.00001), snappedf(q.w, 0.00001)]
	var hips: int = _skeleton.find_bone("Hips")
	if hips != -1:
		var at: Vector3 = _skeleton.get_bone_pose_position(hips)
		record["hips"] = [snappedf(at.x, 0.00001), snappedf(at.y, 0.00001), snappedf(at.z, 0.00001)]
	fits.set_base(_rig_key, record)


## The pose on the figure and its frames, the hands attached as in a match.
func _apply_pose() -> void:
	if _skeleton == null:
		return
	var record: Dictionary = _record()
	var base: Dictionary = fits.base_record(_rig_key)
	RiggedFigure.apply_pose(_skeleton, record, base)
	var right_hand: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_R])
	var left_hand: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_L])
	var two: bool = PoseCategory.two_handed(category)
	var stored: Variant = PoseCategory.frame_of(record, PoseCategory.WEAPON_KEY, fits, category, _k())
	_main_frame = stored if stored is Transform3D else PoseCategory.default_frame(fits, category, right_hand, left_hand if two else null, _k())
	var off: Variant = PoseCategory.frame_of(record, PoseCategory.OFF_KEY, fits, PoseCategory.ONE_HANDED, _k())
	_off_frame = off if off is Transform3D else PoseCategory.default_frame(fits, PoseCategory.ONE_HANDED, left_hand, null, _k())
	if _posed():
		_attach_hands()
	_shield_frame = PoseCategory.shield_frame(_skeleton, _sockets[RigPosing.SHIELD], fits, record, _plain_k())


## The held weapon's own offset from the hands in this pose (`off`: the left one's).
func _nudge(off: bool) -> Transform3D:
	return PoseCategory.nudge(_record(), PoseCategory.OFF_KEY if off else PoseCategory.WEAPON_KEY)


func _set_nudge(off: bool, t: Transform3D) -> void:
	var record: Dictionary = _record().duplicate(true)
	PoseCategory.set_nudge(record, PoseCategory.OFF_KEY if off else PoseCategory.WEAPON_KEY, t)
	fits.set_pose(_rig_key, category, record)


## Skeleton units per inch, without the pose's own size (shields).
func _plain_k() -> float:
	return fits.item_scale(_rig_key) / _scale


## The items that ride on `cat`'s weapon (a bayonet), with a scene.
func _riders_of(cat: String) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in library.item_ids():
		if library.item_attach(id) == cat and library.item_path(id) != "" and _item(id) != null:
			result.append(id)
	return result


## Where each hand attaches (skeleton space): side to point.
func _attachments() -> Dictionary[String, Vector3]:
	var result: Dictionary[String, Vector3] = {}
	var p: Array = PoseCategory.points(fits, category, _record())
	result[RigPosing.RIGHT] = _main_frame * Vector3(p[0])
	if p[1] is Vector3:
		result[RigPosing.LEFT] = _main_frame * Vector3(p[1])
	elif _off_item():
		result[RigPosing.LEFT] = _off_frame * Vector3(PoseCategory.points(fits, PoseCategory.ONE_HANDED)[0])
	return result


func _attach_hands() -> void:
	var attach: Dictionary[String, Vector3] = _attachments()
	for side: String in attach:
		ArmIK.attach(_skeleton, side, _sockets[RigPosing.GRIP_R if side == RigPosing.RIGHT else RigPosing.GRIP_L], attach[side])


## Whether the left hand holds a one-handed item (not a shield).
func _off_item() -> bool:
	return left_id != &"" and _item(left_id).kind != Weapon.Kind.SHIELD


func _shield() -> bool:
	return left_id != &"" and _item(left_id).kind == Weapon.Kind.SHIELD


## The items in the hands (Pose mode), new.
func _build_held() -> void:
	if _held == null:
		return
	for child: Node in _held.get_children():
		child.free()
	_main_node = _add_item(_held, item_id, 1.0) if item_id != &"" else null
	_off_node = _add_item(_held, left_id, 1.0) if _off_item() else null
	_shield_node = _add_item(_held, left_id, 1.0) if _shield() else null
	# A bayonet on the weapon (every model may show one).
	_rider_node = null
	for id: StringName in _riders_of(category):
		if _main_node != null:
			_rider_node = _add_item(_held, id, 1.0)
			_rider_node.set_meta("id", String(id))
			break
	_place_held()


## The items in the hands where the frames are now.
func _place_held() -> void:
	if _main_node != null:
		_main_node.transform = _main_frame * _nudge(false) * PoseCategory.weapon_fit(fits, library.weapon_key(item_id), category)
	if _off_node != null:
		var own: String = PoseCategory.of_item(_item(left_id), library, left_id)
		_off_node.transform = _off_frame * _nudge(true) * PoseCategory.left_fit(fits, library.weapon_key(left_id), own, library.item_mirror_axis(left_id))
	if _shield_node != null:
		_shield_node.transform = _shield_frame * PoseCategory.weapon_fit(fits, library.weapon_key(left_id), PoseCategory.SHIELD)
	if _rider_node != null:
		var id: String = _rider_node.get_meta("id")
		_rider_node.transform = _main_frame * _nudge(false) * PoseCategory.attach_fit(fits, category, id, library.weapon_key(StringName(id)))


## Every weapon of the category on the bench (Markers mode).
func _build_bench() -> void:
	for child: Node in _bench.get_children():
		child.free()
	for key: String in _weapons_shown:
		var id: StringName = _item_of_key(key)
		if id == &"" or (key != weapon_key and not show_others):
			continue
		var node: Node3D = _add_item(_bench, id, 1.0 if key == weapon_key else GHOST_ALPHA)
		node.set_meta("key", key)
	for id: StringName in _riders_of(category):
		var rider: Node3D = _add_item(_bench, id, 1.0)
		rider.set_meta("rider", String(id))
	_place_bench()


func _place_bench() -> void:
	for node: Node in _bench.get_children():
		if node.has_meta("rider"):
			var id: String = node.get_meta("rider")
			(node as Node3D).transform = PoseCategory.attach_fit(fits, category, id, library.weapon_key(StringName(id)))
			continue
		var key: String = node.get_meta("key", "")
		(node as Node3D).transform = _fit_of(key)


func _add_item(parent: Node3D, id: StringName, alpha: float) -> Node3D:
	var holder: Node3D = Node3D.new()
	parent.add_child(holder)
	var scene: PackedScene = load(library.item_path(id)) as PackedScene
	if scene == null:
		return holder
	holder.add_child(scene.instantiate())
	if alpha < 1.0:
		for node: Node in holder.find_children("*", "MeshInstance3D", true, false):
			var ghost: StandardMaterial3D = StandardMaterial3D.new()
			ghost.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			ghost.albedo_color = Color(0.8, 0.85, 1.0, alpha)
			ghost.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			(node as MeshInstance3D).material_override = ghost
	return holder


func _item_of_key(key: String) -> StringName:
	for id: StringName in library.item_ids():
		if library.weapon_key(id) == key and _item(id) != null:
			return id
	return &""


## The world boxes of a node's meshes.
static func _boxes_of(node: Node3D) -> Array:
	var result: Array = []
	if node == null:
		return result
	for mesh: Node in node.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = mesh as MeshInstance3D
		result.append(instance.global_transform * instance.get_aabb())
	return result


static func _centre_of(boxes: Array, fallback: Vector3) -> Vector3:
	if boxes.is_empty():
		return fallback
	var all: AABB = boxes[0]
	for box: AABB in boxes:
		all = all.merge(box)
	return all.get_center()


# --- Handles ---------------------------------------------------------------------


## The handles shown in this mode: name to world position.
func _handles() -> Dictionary[String, Vector3]:
	var result: Dictionary[String, Vector3] = {}
	_boxes.clear()
	if mode == MARKERS:
		var space: Transform3D = _bench.global_transform
		var p: Array = PoseCategory.points(fits, category)
		result[MARKER_R] = space * Vector3(p[0])
		if p[1] is Vector3:
			result[MARKER_L] = space * Vector3(p[1])
		for node: Node in _bench.get_children():
			if node.has_meta("rider"):
				var rider: String = RIDER + String(node.get_meta("rider"))
				_boxes[rider] = _boxes_of(node as Node3D)
				result[rider] = _centre_of(_boxes[rider], space * Vector3(p[0]))
				continue
			var key: String = node.get_meta("key", "")
			_boxes[key] = _boxes_of(node as Node3D)
			if key == weapon_key:
				result[WEAPON] = _centre_of(_boxes[key], space * Vector3(p[0]))
		return result
	if _skeleton == null:
		return result
	var to_world: Transform3D = _skeleton.global_transform
	if mode == BASE:
		_body_handles(result, to_world)
		var hips: int = _skeleton.find_bone("Hips")
		if hips != -1:
			result[HIPS] = to_world * RigPosing.global_pose(_skeleton, hips).origin
		for handle: String in LEG_BONES:
			var bone: int = _skeleton.find_bone(LEG_BONES[handle])
			if bone != -1:
				result[handle] = to_world * RigPosing.global_pose(_skeleton, bone).origin
		return result
	_boxes[WEAPON] = _boxes_of(_main_node)
	var p: Array = PoseCategory.points(fits, category, _record())
	result[WEAPON] = _centre_of(_boxes[WEAPON], to_world * (_main_frame * Vector3(p[0])))
	result[MARKER_R] = to_world * (_main_frame * Vector3(p[0]))
	if p[1] is Vector3:
		result[MARKER_L] = to_world * (_main_frame * Vector3(p[1]))
	if _off_node != null:
		_boxes[OFF] = _boxes_of(_off_node)
		result[OFF] = _centre_of(_boxes[OFF], to_world * _off_frame.origin)
	if _shield_node != null:
		_boxes[SHIELD] = _boxes_of(_shield_node)
		result[SHIELD] = _centre_of(_boxes[SHIELD], to_world * _shield_frame.origin)
	_body_handles(result, to_world)
	return result


## The arm and body handles (Pose and Base pose modes).
func _body_handles(result: Dictionary[String, Vector3], to_world: Transform3D) -> void:
	for side: String in ArmIK.SIDES:
		var right: bool = side == RigPosing.RIGHT
		# At the wrist: apart from the marker the hand holds.
		result[HAND_R if right else HAND_L] = to_world * ArmIK.hand_of(_skeleton, side).origin
		result[ELBOW_R if right else ELBOW_L] = to_world * ArmIK.elbow_of(_skeleton, side)
		result[UPPER_R if right else UPPER_L] = to_world * ArmIK.shoulder_of(_skeleton, side).lerp(ArmIK.elbow_of(_skeleton, side), 0.5)
		result[SHOULDER_R if right else SHOULDER_L] = to_world * ArmIK.shoulder_of(_skeleton, side)
	for entry: Array in [[WAIST, "Spine"], [CHEST, _chest_bone()], [HEAD, "Head"]]:
		var bone: int = _skeleton.find_bone(String(entry[1]))
		if bone != -1:
			result[entry[0]] = to_world * RigPosing.global_pose(_skeleton, bone).origin


## A handle's own axes (world), for the tool and local axis locks.
func _handle_basis(handle: String) -> Basis:
	if mode == MARKERS:
		if handle == WEAPON:
			return (_bench.global_transform.basis * _fit_of(weapon_key).basis).orthonormalized()
		return Basis.IDENTITY
	if _skeleton == null:
		return Basis.IDENTITY
	var to_world: Basis = _skeleton.global_transform.basis
	match handle:
		WEAPON:
			return (to_world * _main_frame.basis * _nudge(false).basis).orthonormalized()
		OFF:
			return (to_world * _off_frame.basis * _nudge(true).basis).orthonormalized()
		UPPER_R, UPPER_L:
			# Y along the bone, shoulder to elbow.
			var side: String = RigPosing.RIGHT if handle == UPPER_R else RigPosing.LEFT
			var along: Vector3 = (to_world * (ArmIK.elbow_of(_skeleton, side) - ArmIK.shoulder_of(_skeleton, side))).normalized()
			var across: Vector3 = along.cross(Vector3.FORWARD if absf(along.z) < 0.9 else Vector3.RIGHT).normalized()
			return Basis(across, along, across.cross(along).normalized())
		HAND_R, HAND_L:
			return (to_world * ArmIK.hand_of(_skeleton, RigPosing.RIGHT if handle == HAND_R else RigPosing.LEFT).basis).orthonormalized()
		SHIELD:
			return (to_world * _shield_frame.basis).orthonormalized()
	return Basis.IDENTITY


## What dragging `handle` does in the tool's mode: the mode if the handle
## allows it, else what it does allow.
func _how_for(handle: String) -> String:
	var parts: int = _parts_of(handle)
	var want: int = {"G": FittingGizmo.MOVE, "R": FittingGizmo.TURN, "S": FittingGizmo.SCALE}[tool_mode]
	if parts & want:
		return tool_mode
	return "R" if parts == FittingGizmo.TURN else "G"


func _parts_of(handle: String) -> int:
	if TURN_ONLY.has(handle):
		return FittingGizmo.TURN
	if MOVE_ONLY.has(handle):
		return FittingGizmo.MOVE
	if handle == WEAPON or handle.begins_with(RIDER):
		return FittingGizmo.MOVE | FittingGizmo.TURN | FittingGizmo.SCALE
	return FittingGizmo.MOVE | FittingGizmo.TURN


func _chest_bone() -> String:
	for name_: String in ["UpperChest", "Chest"]:
		if _skeleton != null and _skeleton.find_bone(name_) != -1:
			return name_
	return "Spine"


## A handle's name as shown.
func _label(handle: String) -> String:
	if handle.begins_with(RIDER):
		var item: Weapon = _item(StringName(handle.trim_prefix(RIDER)))
		return item.name if item != null else handle
	if handle == MARKER_R and category == PoseCategory.SHIELD:
		return "Shield point"
	return handle


## Whether `handle` is shown (its group not hidden).
func _shown(handle: String) -> bool:
	for group: String in _hidden:
		if GROUPS[group].has(handle):
			return false
	return true


func _colour(handle: String) -> Color:
	if handle == WEAPON or handle == OFF or handle == SHIELD or handle.begins_with(RIDER):
		return WEAPON_COLOUR
	if handle.begins_with("Right"):
		return RIGHT_COLOUR
	if handle.begins_with("Left"):
		return LEFT_COLOUR
	return BODY_COLOUR


func _draw() -> void:
	_gizmo.clear()
	var handles: Dictionary[String, Vector3] = _handles()
	for name_: String in handles:
		if _shown(name_):
			_gizmo.handle(name_, handles[name_], PICKED_COLOUR if name_ == picked else _colour(name_), MOVE_ONLY.has(name_))
	_gizmo.hover = picked
	if mode == MARKERS:
		var p: Array = PoseCategory.points(fits, category)
		for i: int in 2:
			if p[i] is Vector3:
				_gizmo.cross(_bench.global_transform * Vector3(p[i]), RIGHT_COLOUR if i == 0 else LEFT_COLOUR, _camera)
	elif _skeleton != null and mode == POSE:
		var to_world: Transform3D = _skeleton.global_transform
		var attach: Dictionary[String, Vector3] = _attachments()
		for side: String in attach:
			var right: bool = side == RigPosing.RIGHT
			var at: Vector3 = to_world * attach[side]
			_gizmo.cross(at, RIGHT_COLOUR if right else LEFT_COLOUR, _camera)
			var grip: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_R if right else RigPosing.GRIP_L])
			if grip != null and (to_world * grip.at).distance_to(at) > ON_MARKER:
				_gizmo.line(at, to_world * grip.at, UiStyle.BAD_COLOUR)
	# The tool on the picked handle; a locked axis as a long line.
	_gizmo.tool_parts = 0
	if handles.has(picked):
		_gizmo.tool_at = _tf.get("at", handles[picked])
		var twist: bool = TWIST.has(picked)
		_gizmo.tool_basis = _handle_basis(picked) if local_axes or twist else Basis.IDENTITY
		_gizmo.tool_only = "turn1" if twist else ""
		var want: int = {"G": FittingGizmo.MOVE, "R": FittingGizmo.TURN, "S": FittingGizmo.SCALE}[tool_mode]
		# A handle that cannot do the mode's shows what it can.
		_gizmo.tool_parts = _parts_of(picked) & want if _parts_of(picked) & want else _parts_of(picked)
	if not _tf.is_empty() and Vector3(_tf["axis"]) != Vector3.ZERO:
		var axis: Vector3 = _tf["axis"]
		var at: Vector3 = _tf["at"]
		var reach: float = _camera.global_position.distance_to(at)
		_gizmo.line(at - axis * reach, at + axis * reach, FittingGizmo.AXIS_COLOURS[maxi(int(_tf["axis_key"]), 0)])
	_gizmo.draw(_camera)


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
		KEY_G, KEY_R, KEY_S:
			var how: String = {KEY_G: "G", KEY_R: "R", KEY_S: "S"}[key]
			pick_tool_mode(how)
			_start(picked, how, get_viewport().get_mouse_position(), false)
		KEY_X, KEY_Y, KEY_Z:
			_lock([KEY_X, KEY_Y, KEY_Z].find(key))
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


## X, Y, Z during a transform: the world axis, pressed again the handle's own,
## a third time free.
func _lock(axis: int) -> void:
	if _tf.is_empty() or TWIST.has(String(_tf["handle"])):
		return
	if int(_tf["axis_key"]) != axis:
		_tf["axis_key"] = axis
		_tf["axis_local"] = false
	elif not bool(_tf["axis_local"]):
		_tf["axis_local"] = true
	else:
		_tf["axis_key"] = -1
	var index: int = int(_tf["axis_key"])
	_tf["axis"] = Vector3.ZERO if index == -1 else (_handle_basis(_tf["handle"]) if bool(_tf["axis_local"]) else Basis.IDENTITY)[index].normalized()
	_update(get_viewport().get_mouse_position())
	_fill_status()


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
	elif event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_left_press(event.position)
		else:
			_press = {}
			if not _tf.is_empty() and bool(_tf["drag"]):
				_confirm()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed and not _tf.is_empty():
			_cancel()
		else:
			_orbiting = event.pressed
	elif event.button_index == MOUSE_BUTTON_MIDDLE:
		_panning = event.pressed and event.shift_pressed
		_orbiting = event.pressed and not event.shift_pressed


func _left_press(mouse: Vector2) -> void:
	if not _tf.is_empty():
		_confirm()
		return
	# The tool first: an arrow moves along its axis, a ring turns about it.
	var part: String = _gizmo.pick_tool(_camera, mouse)
	if part != "" and picked != "":
		_gizmo.tool_hover = part
		if part == "view" or part == "scale":
			# Free: about the line of sight, or scaled.
			_start(picked, "R" if part == "view" else "S", mouse, true)
			return
		_start(picked, "G" if part.begins_with("move") else "R", mouse, true)
		_tf["axis_key"] = int(part.right(1))
		_tf["axis_local"] = local_axes
		_tf["axis"] = _gizmo.tool_axis(part)
		return
	# Handles on top of each other (a hand on its marker): clicking again picks the next.
	var near: Array[String] = _gizmo.pick_all(_camera, mouse)
	var hit: String = ""
	if not near.is_empty():
		hit = near[(near.find(picked) + 1) % near.size()] if near.has(picked) else near[0]
	if hit == "":
		hit = _pick_box(mouse)
	if mode == MARKERS and _weapons_shown.has(hit):
		if hit != weapon_key:
			weapon_key = hit
			_build_bench()
			_fill_panels()
		hit = WEAPON
	picked = hit
	if hit != "":
		_press = {"handle": hit, "mouse": mouse}
	_fill_status()


## The weapon whose mesh the mouse is over (nearest), or "".
func _pick_box(mouse: Vector2) -> String:
	var from: Vector3 = _camera.project_ray_origin(mouse)
	var way: Vector3 = _camera.project_ray_normal(mouse)
	var best: String = ""
	var best_distance: float = INF
	for name_: String in _boxes:
		for box: AABB in _boxes[name_]:
			var hit: Variant = box.intersects_ray(from, way)
			if hit is Vector3 and from.distance_to(hit) < best_distance:
				best_distance = from.distance_to(hit)
				best = name_
	# A ghost behind the picked weapon does not take the click from it.
	if mode == MARKERS and best != "" and best != weapon_key:
		for box: AABB in _boxes.get(weapon_key, []):
			if box.intersects_ray(from, way) is Vector3:
				return weapon_key
	return best


func _mouse_motion(event: InputEventMouseMotion) -> void:
	if not _tf.is_empty():
		_update(event.position)
	elif not _press.is_empty() and Vector2(_press["mouse"]).distance_to(event.position) > DRAG_PIXELS:
		var handle: String = _press["handle"]
		_press = {}
		_start(handle, _how_for(handle), event.position, true)
		_update(event.position)
	elif _orbiting:
		_yaw -= event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.008, -1.5, 1.5)
		_place_camera()
	elif _panning:
		var s: float = _distance * 0.0015
		_focus += (-_camera.global_basis.x * event.relative.x + _camera.global_basis.y * event.relative.y) * s
		_place_camera()
	else:
		_gizmo.tool_hover = _gizmo.pick_tool(_camera, event.position) if picked != "" else ""


# --- Transforms ---------------------------------------------------------------------


## Starts moving ("G") or turning ("R") `handle` from the mouse at `mouse`;
## `drag`: ends when the button is let go.
func _start(handle: String, how: String, mouse: Vector2, drag: bool) -> void:
	var handles: Dictionary[String, Vector3] = _handles()
	if handle == "" or not handles.has(handle) or not _tf.is_empty():
		return
	if TURN_ONLY.has(handle):
		how = "R"
	if MOVE_ONLY.has(handle):
		how = "G"
	if how == "S" and handle != WEAPON and not (handle == OFF and move_alone):
		return
	var twist: bool = TWIST.has(handle)
	_tf = {
		"handle": handle, "how": how, "axis": Vector3.ZERO, "axis_key": -1, "axis_local": false, "mouse": mouse,
		"at": handles[handle], "drag": drag, "data": fits.snapshot(),
		"bones": RigPosing.snapshot(_skeleton) if _skeleton != null else [], "main": _main_frame, "off": _off_frame, "shield": _shield_frame,
		"pose_scale": _pose_scale(), "factor": 1.0,
	}
	if twist:
		# Only about its own length.
		_tf["axis"] = _handle_basis(handle).y
		_tf["axis_key"] = 1
		_tf["axis_local"] = true
	_fill_status()


## The move or turn the mouse asks for, in world space.
func _world_change(mouse: Vector2) -> Transform3D:
	var at: Vector3 = _tf["at"]
	var start: Vector2 = _tf["mouse"]
	var axis: Vector3 = _tf["axis"]
	if String(_tf["how"]) == "G":
		var move: Vector3
		if axis == Vector3.ZERO:
			move = FittingGizmo.on_plane(_camera, mouse, at) - FittingGizmo.on_plane(_camera, start, at)
		else:
			move = axis * (_along(mouse, at, axis) - _along(start, at, axis))
		return Transform3D(Basis(), move)
	var centre: Vector2 = _camera.unproject_position(at)
	if String(_tf["how"]) == "S":
		# As Blender: the mouse's distance from the middle against where it began.
		var f: float = clampf((mouse - centre).length() / maxf((start - centre).length(), 1.0), 0.05, 20.0)
		_tf["factor"] = f
		return Transform3D(Basis() * f, at - at * f)
	var a0: float = (start - centre).angle()
	var a1: float = (mouse - centre).angle()
	var turn_axis: Vector3 = _camera.global_basis.z if axis == Vector3.ZERO else axis
	var sign_: float = 1.0 if turn_axis.dot(_camera.global_basis.z) >= 0.0 else -1.0
	var turn: Basis = Basis(turn_axis, -wrapf(a1 - a0, -PI, PI) * sign_)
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
			fits.set_weapon_fit(_fit_key(weapon_key), t * _fit_of(weapon_key))
		elif handle.begins_with(RIDER):
			var id: String = handle.trim_prefix(RIDER)
			fits.set_attach_fit(category, id, t * PoseCategory.attach_fit(fits, category, id, library.weapon_key(StringName(id))))
		else:
			var index: int = 0 if handle == MARKER_R else 1
			fits.set_category_marker(category, PoseCategory.RIGHT if index == 0 else PoseCategory.LEFT, t * Vector3(PoseCategory.points(fits, category)[index]))
		_place_bench()
		_fill_sizes()
		return
	RigPosing.restore(_skeleton, _tf["bones"])
	if mode == BASE:
		_update_base(handle, String(_tf["how"]) == "G", _in_space(change, _skeleton.global_transform))
		return
	_main_frame = _tf["main"]
	_off_frame = _tf["off"]
	var s: Transform3D = _in_space(change, _skeleton.global_transform)
	if move_alone and (handle == WEAPON or handle == OFF):
		# The weapon alone: its offset from the hands, the hands kept.
		var off: bool = handle == OFF
		var frame: Transform3D = _off_frame if off else _main_frame
		_set_nudge(off, frame.affine_inverse() * s * frame * _nudge(off))
		_attach_hands()
		_keep_pose()
		_place_held()
		return
	if String(_tf["how"]) == "S":
		_size_pose(float(_tf["pose_scale"]) * float(_tf["factor"]))
		return
	var moving: bool = String(_tf["how"]) == "G"
	var attach: Dictionary[String, Vector3] = _attachments()
	match handle:
		WEAPON:
			_carry(s, false)
		OFF:
			_carry(s, true)
		HAND_R, HAND_L:
			var side: String = RigPosing.RIGHT if handle == HAND_R else RigPosing.LEFT
			if moving and attach.has(side):
				# A hand holding a weapon moves it.
				_carry(s, side == RigPosing.LEFT and not PoseCategory.two_handed(category))
			else:
				ArmIK.solve(_skeleton, side, (s * ArmIK.hand_of(_skeleton, side)).orthonormalized(), ArmIK.elbow_of(_skeleton, side))
		MARKER_R, MARKER_L:
			# This model's own marker, moved on the weapon as it sits: the hand
			# follows. Kept as an offset from the shared marker, so it moves
			# along when that one is moved (Markers mode).
			var index: int = 0 if handle == MARKER_R else 1
			var side: String = PoseCategory.RIGHT if index == 0 else PoseCategory.LEFT
			var record: Dictionary = _record().duplicate(true)
			var point: Vector3 = PoseCategory.points(fits, category, record)[index]
			var shared: Vector3 = PoseCategory.points(fits, category)[index]
			PoseCategory.set_marker_offset(record, side, _main_frame.affine_inverse() * (s * (_main_frame * point)) - shared)
			fits.set_pose(_rig_key, category, record)
		ELBOW_R, ELBOW_L:
			var side: String = RigPosing.RIGHT if handle == ELBOW_R else RigPosing.LEFT
			if moving:
				# Where the elbow points; the hand stays.
				ArmIK.solve(_skeleton, side, ArmIK.hand_of(_skeleton, side), s * ArmIK.elbow_of(_skeleton, side))
			elif attach.has(side):
				# The forearm swings about the elbow, the weapon in its hand with it.
				_carry(s, side == RigPosing.LEFT and not PoseCategory.two_handed(category))
			else:
				ArmIK.solve(_skeleton, side, (s * ArmIK.hand_of(_skeleton, side)).orthonormalized(), s * ArmIK.elbow_of(_skeleton, side))
		SHOULDER_R, SHOULDER_L:
			var side: String = RigPosing.RIGHT if handle == SHOULDER_R else RigPosing.LEFT
			if moving:
				ArmIK.aim_shoulder(_skeleton, side, s * ArmIK.shoulder_of(_skeleton, side))
			else:
				ArmIK.turn_bone(_skeleton, side + "Shoulder", s.basis)
		UPPER_R, UPPER_L:
			ArmIK.turn_bone(_skeleton, (RigPosing.RIGHT if handle == UPPER_R else RigPosing.LEFT) + "UpperArm", s.basis)
		WAIST:
			ArmIK.turn_bone(_skeleton, "Spine", s.basis)
		CHEST:
			ArmIK.turn_bone(_skeleton, _chest_bone(), s.basis)
		HEAD:
			ArmIK.turn_bone(_skeleton, "Head", s.basis)
		SHIELD:
			_shield_frame = s * Transform3D(_tf["shield"])
	_attach_hands()
	if handle != SHIELD:
		# The shield rides on the forearm, wherever the arm went.
		_shield_frame = PoseCategory.shield_frame(_skeleton, _sockets[RigPosing.SHIELD], fits, _record(), _plain_k())
	_keep_pose()
	_place_held()


## Base pose mode: `handle` moved (`moving`) or turned by `s` (skeleton space).
func _update_base(handle: String, moving: bool, s: Transform3D) -> void:
	match handle:
		HAND_R, HAND_L:
			var side: String = RigPosing.RIGHT if handle == HAND_R else RigPosing.LEFT
			ArmIK.solve(_skeleton, side, (s * ArmIK.hand_of(_skeleton, side)).orthonormalized(), ArmIK.elbow_of(_skeleton, side))
		ELBOW_R, ELBOW_L:
			var side: String = RigPosing.RIGHT if handle == ELBOW_R else RigPosing.LEFT
			if moving:
				ArmIK.solve(_skeleton, side, ArmIK.hand_of(_skeleton, side), s * ArmIK.elbow_of(_skeleton, side))
			else:
				ArmIK.solve(_skeleton, side, (s * ArmIK.hand_of(_skeleton, side)).orthonormalized(), s * ArmIK.elbow_of(_skeleton, side))
		SHOULDER_R, SHOULDER_L:
			var side: String = RigPosing.RIGHT if handle == SHOULDER_R else RigPosing.LEFT
			if moving:
				ArmIK.aim_shoulder(_skeleton, side, s * ArmIK.shoulder_of(_skeleton, side))
			else:
				ArmIK.turn_bone(_skeleton, side + "Shoulder", s.basis)
		UPPER_R, UPPER_L:
			ArmIK.turn_bone(_skeleton, (RigPosing.RIGHT if handle == UPPER_R else RigPosing.LEFT) + "UpperArm", s.basis)
		WAIST:
			ArmIK.turn_bone(_skeleton, "Spine", s.basis)
		CHEST:
			ArmIK.turn_bone(_skeleton, _chest_bone(), s.basis)
		HEAD:
			ArmIK.turn_bone(_skeleton, "Head", s.basis)
		HIPS:
			var hips: int = _skeleton.find_bone("Hips")
			if moving:
				var parent: int = _skeleton.get_bone_parent(hips)
				var above: Transform3D = RigPosing.global_pose(_skeleton, parent) if parent != -1 else Transform3D.IDENTITY
				var at: Vector3 = RigPosing.global_pose(_skeleton, hips).origin
				_skeleton.set_bone_pose_position(hips, above.affine_inverse() * (s * at))
			else:
				ArmIK.turn_bone(_skeleton, "Hips", s.basis)
		_:
			if LEG_BONES.has(handle):
				ArmIK.turn_bone(_skeleton, LEG_BONES[handle], s.basis)
	_keep_base()


## Base pose mode: the hips up or down until the lowest foot (or knee) is on
## the ground, as the figure stood when sculpted.
func ground_base() -> void:
	if _skeleton == null:
		return
	_change(func() -> void:
		var now: Array[Transform3D] = RigPosing.snapshot(_skeleton)
		RigPosing.base_pose(_skeleton)
		var lows: Dictionary = RigPosing.ground_points(_skeleton)
		RigPosing.restore(_skeleton, now)
		RigPosing.ground(_skeleton, lows)
		_keep_base())


## Base pose mode: back to the generated stance (or the pose as sculpted).
func reset_base() -> void:
	_change(func() -> void: fits.set_base(_rig_key, {}))


## Moves the weapon frame (or the left one, `off`) by `s` (skeleton space),
## the hands holding it carried along, turned with it.
func _carry(s: Transform3D, off: bool) -> void:
	var held: Array[String] = []
	if off:
		_off_frame = s * _off_frame
		held.append(RigPosing.LEFT)
	else:
		_main_frame = s * _main_frame
		held.append(RigPosing.RIGHT)
		if PoseCategory.two_handed(category):
			held.append(RigPosing.LEFT)
	for side: String in held:
		ArmIK.solve(_skeleton, side, (s * ArmIK.hand_of(_skeleton, side)).orthonormalized(), s * ArmIK.elbow_of(_skeleton, side))


## Ends the transform, keeping it: saved.
func _confirm() -> void:
	if _tf.is_empty():
		return
	var before: Dictionary = _tf["data"]
	_tf = {}
	_gizmo.tool_hover = ""
	_push_undo(before)
	_save()
	_fill_panels()


func _cancel() -> void:
	if _tf.is_empty():
		return
	fits.restore(_tf["data"])
	_tf = {}
	_refresh()


## Keeps the figure as it is now as the category's pose: its bones and frames.
func _keep_pose() -> void:
	var record: Dictionary = _record().duplicate(true)
	record.erase("hands")
	record["bones"] = ArmIK.read_bones(_skeleton)
	record[PoseCategory.WEAPON_KEY] = FigureFits.to_matrix(PoseCategory.anchor_of(_main_frame, fits, category, record))
	if category == PoseCategory.ONE_HANDED:
		record[PoseCategory.OFF_KEY] = FigureFits.to_matrix(PoseCategory.anchor_of(_off_frame, fits, PoseCategory.ONE_HANDED))
	if _shield():
		record[PoseCategory.SHIELD_KEY] = FigureFits.to_matrix(PoseCategory.shield_anchor(_skeleton, _sockets[RigPosing.SHIELD], fits, _shield_frame))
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
	# Every weapon on every model (what a model carries is decided elsewhere).
	if _plain_library == null:
		_plain_library = library
	library = _plain_library.all_versions()
	picked = ""
	_build_figure()
	_categories_shown = _mode_categories()
	if not _categories_shown.has(category):
		category = _categories_shown[0] if not _categories_shown.is_empty() else PoseCategory.ONE_HANDED
	pick_category(category)


func pick_mode(value: String) -> void:
	mode = value
	picked = ""
	_categories_shown = _mode_categories()
	if not _categories_shown.has(category):
		category = _categories_shown[0] if not _categories_shown.is_empty() else PoseCategory.ONE_HANDED
		pick_category(category)
	if mode != MARKERS and _skeleton != null:
		_look_at_figure()
	else:
		_focus = BENCH
		_distance = 2.2
		_place_camera()
	_refresh()


func pick_category(value: String) -> void:
	category = value
	# Only a one-handed item is held in the left hand, mirrored.
	if category != PoseCategory.ONE_HANDED:
		mirrored = false
	picked = ""
	_items_shown = _items_of(category)
	item_id = _items_shown[0] if not _items_shown.is_empty() else &""
	_lefts_shown = _left_items()
	left_id = &""
	_weapons_shown = _weapon_keys(category)
	if not _weapons_shown.has(weapon_key):
		weapon_key = _weapons_shown[0] if not _weapons_shown.is_empty() else ""
	_refresh()


func pick_tool_mode(how: String) -> void:
	tool_mode = how
	for value: String in _tool_buttons:
		_tool_buttons[value].set_pressed_no_signal(value == how)
	_gizmo.tool_hover = ""


## The left arm and its item made the mirror of the right (one-handed).
func mirror_right() -> void:
	_change(func() -> void:
		_apply_pose()
		var flip: Transform3D = Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
		_off_frame = flip * _main_frame
		ArmIK.mirror(_skeleton, RigPosing.RIGHT, RigPosing.LEFT, _sockets)
		_attach_hands()
		_keep_pose()
	)


## Back to the figure as sculpted for this category.
## The held weapons back where the hands hold them (no offset of their own).
func reset_nudge() -> void:
	_change(func() -> void:
		if item_id != &"":
			_set_nudge(false, Transform3D.IDENTITY)
		if _off_item():
			_set_nudge(true, Transform3D.IDENTITY))


## This model's markers back on the shared ones (no offsets of its own).
func reset_own_markers() -> void:
	_change(func() -> void:
		var record: Dictionary = _record().duplicate(true)
		record.erase("markers")
		fits.set_pose(_rig_key, category, record))


func reset_pose() -> void:
	_change(func() -> void: fits.set_pose(_rig_key, category, {}))


## This model's weapons in this category at `size` (1: as fitted), the
## right hand keeping its grip, the left hand following.
func _size_pose(size: float) -> void:
	var was: float = _k()
	var record: Dictionary = _record().duplicate(true)
	record["scale"] = snappedf(clampf(size, 0.2, 5.0), 0.001)
	fits.set_pose(_rig_key, category, record)
	if absf(was) > 0.000001:
		_main_frame = _rescale(_main_frame, category, _k(), _record())
		_off_frame = _rescale(_off_frame, PoseCategory.ONE_HANDED, _k())
	_attach_hands()
	_keep_pose()
	_place_held()
	_fill_sizes()


func set_pose_size(size: float) -> void:
	_change(func() -> void:
		_apply_pose()
		_size_pose(size)
	)


## The picked weapon at `size` times its 020c size, about its middle.
func set_weapon_size(size: float) -> void:
	_change(func() -> void:
		var fit: Transform3D = _fit_of(weapon_key)
		var centre: Vector3 = _bench.global_transform.affine_inverse() * _handles().get(WEAPON, _bench.global_position)
		var f: float = clampf(size, 0.05, 20.0) / maxf(_fit_size(), 0.000001)
		fits.set_weapon_fit(_fit_key(weapon_key), Transform3D(Basis() * f, centre - centre * f) * fit)
	)


func _fill_sizes() -> void:
	var was: bool = _filling
	_filling = true
	if _pose_size != null:
		_pose_size.set_value_no_signal(_pose_scale())
	if _weapon_size != null:
		_weapon_size.set_value_no_signal(_fit_size())
	_filling = was


## Shows the weapons as held mirrored in the left hand (`on`), to fit them
## apart, or as held.
func set_mirrored(on: bool) -> void:
	mirrored = on
	if _mirror_check != null:
		_mirror_check.set_pressed_no_signal(on)
	_build_bench()
	_fill_sizes()


## The picked weapon back on its 020c grip.
func reset_weapon() -> void:
	_change(func() -> void: fits.set_weapon_fit(_fit_key(weapon_key), null))


func reset_markers() -> void:
	_change(func() -> void:
		fits.set_category_marker(category, PoseCategory.RIGHT, null)
		fits.set_category_marker(category, PoseCategory.LEFT, null)
	)


# --- What a unit carries -----------------------------------------------------------------


## The categories the picker lists: Pose mode the model's, Markers mode
## every one and the shields.
func _mode_categories() -> Array[String]:
	if mode == MARKERS:
		var all: Array[String] = PoseCategory.ALL.duplicate()
		all.append(PoseCategory.SHIELD)
		return all
	return _categories_of(units.get_unit(unit_id))


## The categories with a weapon (every model can hold every weapon; what a
## model carries is decided elsewhere).
func _categories_of(_unit: Unit) -> Array[String]:
	var result: Array[String] = []
	for name_: String in PoseCategory.ALL:
		if name_ == PoseCategory.ONE_HANDED or not _items_of(name_).is_empty():
			result.append(name_)
	return result


## The items of `name_` with a scene, every faction's version, by name.
func _items_of(name_: String) -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in library.item_ids():
		var item: Weapon = _item(id)
		if item == null or library.item_path(id) == "":
			continue
		if (item.kind == Weapon.Kind.SHIELD) != (name_ == PoseCategory.SHIELD):
			continue
		if name_ != PoseCategory.SHIELD and PoseCategory.of_item(item, library, id) != name_:
			continue
		result.append(id)
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return _item_name(a) < _item_name(b))
	return result


## What may be in the left hand: shields, and one-handed items in the one-handed pose.
func _left_items() -> Array[StringName]:
	var result: Array[StringName] = []
	for id: StringName in library.item_ids():
		var item: Weapon = _item(id)
		if item == null or library.item_path(id) == "":
			continue
		if item.kind == Weapon.Kind.SHIELD or (category == PoseCategory.ONE_HANDED and PoseCategory.of_item(item, library, id) == PoseCategory.ONE_HANDED):
			result.append(id)
	result.sort_custom(func(a: StringName, b: StringName) -> bool: return _item_name(a) < _item_name(b))
	return result


## The weapon keys of a category (every item's, not only one unit's).
func _weapon_keys(name_: String) -> Array[String]:
	var result: Array[String] = []
	for id: StringName in _items_of(name_):
		var key: String = library.weapon_key(id)
		if key != "" and not result.has(key):
			result.append(key)
	result.sort()
	return result


## The catalog's item for an id of the library (a version id: its item's).
func _item(id: StringName) -> Weapon:
	return catalog.get_item(FigureLibrary.base_id(id))


## The name shown for an item id (a faction's version: its faction too).
func _item_name(id: StringName) -> String:
	var faction: String = FigureLibrary.version_of(id)
	var name_: String = _item(id).name
	return name_ if faction == "" else "%s (%s)" % [name_, faction.capitalize()]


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
	for entry: Array in [[POSE, "Pose"], [MARKERS, "Markers"], [BASE, "Base pose"]]:
		var button: Button = UiStyle.button(String(entry[1]), "Mode%s" % String(entry[1]).replace(" ", ""))
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value: String = entry[0]
		button.pressed.connect(func() -> void: pick_mode(value))
		mode_row.add_child(button)
		_mode_buttons[value] = button
	_category_tag = _tag("Category")
	left.add_child(_category_tag)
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
	_mirror_row = HBoxContainer.new()
	_pose_box.add_child(_mirror_row)
	_small_button(_mirror_row, "Mirror right arm to left", mirror_right)
	_pose_box.add_child(_tag("Weapon size, this model in this category"))
	_pose_size = _size_box(_pose_box, set_pose_size)
	var pose_row: HBoxContainer = HBoxContainer.new()
	_pose_box.add_child(pose_row)
	_small_button(pose_row, "Reset pose", reset_pose)
	_small_button(pose_row, "Weapon back in hands", reset_nudge)
	_small_button(pose_row, "Shared markers", reset_own_markers)

	_marker_box = VBoxContainer.new()
	left.add_child(_marker_box)
	_marker_box.add_child(_tag("Weapon (or click one)"))
	_weapon_pick = _option(_marker_box, func(index: int) -> void:
		weapon_key = _weapons_shown[index]
		picked = WEAPON
		_refresh())
	_marker_box.add_child(_tag("Weapon size (every model; 1 = as first fitted)"))
	_weapon_size = _size_box(_marker_box, set_weapon_size)
	var marker_row: HBoxContainer = HBoxContainer.new()
	_marker_box.add_child(marker_row)
	_small_button(marker_row, "Reset weapon", reset_weapon)
	_small_button(marker_row, "Reset markers", reset_markers)

	_base_box = VBoxContainer.new()
	left.add_child(_base_box)
	_base_box.add_child(_tag("This model's base pose"))
	var base_row: HBoxContainer = HBoxContainer.new()
	_base_box.add_child(base_row)
	_small_button(base_row, "Feet on the ground", ground_base)
	_small_button(base_row, "Generated pose", reset_base)
	var others: CheckBox = CheckBox.new()
	others.text = "Show the other weapons faintly"
	others.focus_mode = Control.FOCUS_NONE
	others.toggled.connect(func(on: bool) -> void:
		show_others = on
		_build_bench())
	_marker_box.add_child(others)
	_mirror_check = CheckBox.new()
	_mirror_check.text = "Left hand, mirrored (fitted apart)"
	_mirror_check.focus_mode = Control.FOCUS_NONE
	_mirror_check.toggled.connect(set_mirrored)
	_marker_box.add_child(_mirror_check)

	var tool_row: HBoxContainer = HBoxContainer.new()
	left.add_child(tool_row)
	for how: String in TOOL_MODES:
		var button: Button = UiStyle.button("%s (%s)" % [TOOL_MODES[how], how], "Tool%s" % TOOL_MODES[how])
		button.toggle_mode = true
		button.focus_mode = Control.FOCUS_NONE
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 14)
		var value: String = how
		button.pressed.connect(func() -> void: pick_tool_mode(value))
		tool_row.add_child(button)
		_tool_buttons[how] = button
	var axes: CheckBox = CheckBox.new()
	axes.text = "Tool on the handle's own axes"
	axes.focus_mode = Control.FOCUS_NONE
	axes.toggled.connect(func(on: bool) -> void: local_axes = on)
	left.add_child(axes)
	_alone_box = CheckBox.new()
	_alone_box.text = "Move the weapon alone (hands stay)"
	_alone_box.focus_mode = Control.FOCUS_NONE
	_alone_box.toggled.connect(func(on: bool) -> void:
		move_alone = on
		_fill_status())
	left.add_child(_alone_box)
	var group_row: HFlowContainer = HFlowContainer.new()
	left.add_child(group_row)
	for group: String in GROUPS:
		var shown: CheckBox = CheckBox.new()
		shown.text = group
		shown.button_pressed = true
		shown.focus_mode = Control.FOCUS_NONE
		shown.add_theme_font_size_override("font_size", 13)
		var name_: String = group
		shown.toggled.connect(func(on: bool) -> void:
			if on:
				_hidden.erase(name_)
			else:
				_hidden.append(name_)
				if GROUPS[name_].has(picked):
					picked = ""
			_fill_panels())
		group_row.add_child(shown)
	left.add_child(_tag("Handles (or click the weapon)"))
	_handle_box = HFlowContainer.new()
	left.add_child(_handle_box)
	_status = UiStyle.rich(14)
	_status.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_status)
	left.add_child(UiStyle.label(
		"Click a handle or the weapon; pick Move, Rotate or Scale. Drag an arrow to move along it, a ring to turn about it, the handle to do it freely. "
		+ "White ring: turn about the line of sight; white square or S: scale the weapon. Or G move / R rotate, X Y Z lock an axis (twice: its own), click or Enter confirm, right click or Esc cancel. "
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
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(box)
	return box


func _size_box(parent: Control, on_set: Callable) -> SpinBox:
	var box: SpinBox = SpinBox.new()
	box.min_value = 0.05
	box.max_value = 20.0
	box.step = 0.01
	box.value = 1.0
	box.suffix = "×"
	box.value_changed.connect(func(value: float) -> void:
		if not _filling:
			on_set.call(value))
	parent.add_child(box)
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


func _small_button(parent: Control, text: String, on_press: Callable, fill: bool = true) -> void:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 13)
	if fill:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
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
		_category_pick.add_item("%s%s" % [PoseCategory.NAMES.get(name_, "Shield"), "" if done or mode == MARKERS else "  (not posed)"])
	_category_pick.select(_categories_shown.find(category))
	_pose_box.visible = mode == POSE
	_mirror_row.visible = category == PoseCategory.ONE_HANDED
	_marker_box.visible = mode == MARKERS
	_mirror_check.visible = category == PoseCategory.ONE_HANDED
	_mirror_check.set_pressed_no_signal(mirrored)
	_base_box.visible = mode == BASE
	_category_pick.visible = mode != BASE
	_category_tag.visible = mode != BASE
	_fill_list(_item_pick, _items_shown, item_id)
	_fill_list(_left_pick, _lefts_shown, left_id)
	_weapon_pick.clear()
	for key: String in _weapons_shown:
		_weapon_pick.add_item(key)
	_weapon_pick.select(_weapons_shown.find(weapon_key))
	_fill_sizes()
	for child: Node in _handle_box.get_children():
		child.free()
	for name_: String in _handles():
		if not _shown(name_):
			continue
		var handle: String = name_
		_small_button(_handle_box, _label(name_), func() -> void:
			picked = handle
			_fill_status(), false)
	_filling = false
	_fill_status()


func _fill_list(pick: OptionButton, ids: Array[StringName], current: StringName) -> void:
	pick.clear()
	pick.add_item("Nothing")
	for id: StringName in ids:
		pick.add_item(_item_name(id))
	pick.select(ids.find(current) + 1)


func _fill_status() -> void:
	var lines: PackedStringArray = PackedStringArray()
	if not _tf.is_empty():
		var axis: int = int(_tf["axis_key"])
		lines.append("[color=#ffe066]%s %s%s[/color]" % [
			{"G": "Moving", "R": "Turning", "S": "Scaling"}[String(_tf["how"])], _tf["handle"],
			"" if axis == -1 else " along %s%s" % ["XYZ"[axis], " (own)" if bool(_tf["axis_local"]) else ""]])
	elif picked != "":
		lines.append("Picked: [b]%s[/b]" % _label(picked))
		if mode == POSE and (picked == MARKER_R or picked == MARKER_L):
			lines.append("[color=#9a9a9e]A shared marker: moving it changes this category for every model.[/color]")
	else:
		lines.append("Click a handle or the weapon to pick it.")
	if mode == POSE and _skeleton != null:
		if not _posed():
			lines.append("[color=#9a9a9e]No pose yet: the figure as sculpted. Any change starts one, the hands then on the markers.[/color]")
		var attach: Dictionary[String, Vector3] = _attachments()
		for side: String in attach:
			var grip: GripMarks.Hand = RigPosing.posed(_skeleton, _sockets[RigPosing.GRIP_R if side == RigPosing.RIGHT else RigPosing.GRIP_L])
			var gap: float = grip.at.distance_to(attach[side]) * _scale if grip != null else 0.0
			if gap > ON_MARKER:
				lines.append("[color=#ff806b]%s hand cannot reach its marker: %.2f\" short[/color]" % [side, gap])
		var missing: PackedStringArray = PackedStringArray()
		for name_: String in _categories_shown:
			if not fits.has_pose(_rig_key, name_):
				missing.append(PoseCategory.NAMES[name_])
		if not missing.is_empty():
			lines.append("[color=#9a9a9e]Not posed yet: %s[/color]" % ", ".join(missing))
	elif mode == BASE:
		lines.append("The base pose: the legs and hips always stand in it; the arms, body and head until a category is posed. Saved for this model.")
		if not fits.has_own_base(_rig_key):
			lines.append("[color=#9a9a9e]%s[/color]" % ("The generated pose: any change makes it this model's own." if not fits.base_record(_rig_key).is_empty() else "No base pose: the figure as sculpted. Any change starts one."))
	elif mode == MARKERS:
		lines.append("The two markers are shared by every weapon of the category: move each weapon onto them. A model's own marker moves (Pose mode) stay as offsets from these.")
	_status.text = "\n".join(lines)


func back_to_start() -> void:
	var tree: SceneTree = get_tree()
	var start: Node = load(START_SCENE).instantiate()
	tree.root.add_child(start)
	tree.current_scene = start
	queue_free()

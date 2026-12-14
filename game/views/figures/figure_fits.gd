class_name FigureFits
extends RefCounted
## Briefs 020b and 020c: what the owner set in the fitting room, one private
## JSON file. Not part of the rules-data hash. Since 020c (format version 2)
## it holds marks, not placements: where each hand holds on each figure pose,
## where each weapon is held (GripMarks), and the few per-pair settings left:
## pins, "cannot hold" and nudges. Weapons are clipped into hands from the
## marks (GripFitting). The 020b placements ("figures", "items") are not read
## any more but are left in the file untouched.
##
##   {"version": 2, "figures": {...020b...}, "items": {...020b...},
##    "grips": {"margin": 0.3,
##      "figures": {"Yeoman-2h-ranged": {"RightHand": HAND, "LeftHand": HAND,
##          "Back": HAND, "ShieldBack": HAND, "LeftHip": HAND, "RightHip": HAND,
##          "main": "RightHand", "pins": ["rifle", "heavy_flamethrower"],
##          "cannot": ["polearm"], "nudges": {"heavy_flamethrower": FIT},
##          "size": 1.0, "lift": 0.0}},
##      "weapons": {"Heavy-Flamer": GRIPS}}}
##   HAND and GRIPS: see GripMarks. FIT: {"position": [x, y, z], "rotation": [x, y, z] (degrees)}
##
## "figures" are keyed by the figure's setup scene's name, "weapons" by the
## weapon's (FigureLibrary.key_of()): items sharing a mesh share its marks.
## "main": the hand that holds a two-handed weapon's grip (else the right). "pins": item ids or kinds this pose is taken for when drawn.
## "cannot": item ids or kinds this pose never holds.
##
## Brief 020d adds the "rigged" section (rigged figures, keyed by their rig
## scene's name) and two weapon marks, the hand pose of each grip:
##   "rigged": {"figures": {"Lieutenant": {"sockets": {"grip_R": SOCKET, ...},
##                                         "size": 1.0, "lift": 0.0, "item_scale": 1.0,
##                                         "poses": {CATEGORY: POSE}}},
##              "categories": {CATEGORY: {"right": [x, y, z], "left": [x, y, z]}},
##              "weapon_fits": {"Rifle": MATRIX, "Trench-Shield": MATRIX},
##              "attach_fits": {CATEGORY: {"bayonet": MATRIX}}}
##   The category "shield" (PoseCategory.SHIELD) has one marker, "right".
##   Finger poses ("hands") are no longer read: hands stay as sculpted.
##   SOCKET: HAND plus "bone". CATEGORY: PoseCategory. Brief 020e:
##   POSE: {"bones": {bone: [x, y, z, w] (its local pose rotation)},
##          "shield": MATRIX (a held shield on the shield socket's bone,
##          PoseCategory.shield_frame()),
##          "weapon": MATRIX, "off": MATRIX, "scale": the size of the
##          category's weapons on this figure (1: as fitted)} ("weapon", "off": where the held
##          category frames sit, PoseCategory.anchor_of());
##   MATRIX: to_matrix(). Older keys ("stances", "pins", weapons'
##   "main_pose") are no longer read.
## Saved to FILE; an exported build cannot write there and saves to
## USER_FILE, which is read first when it exists.

const FILE: String = "res://data/private/figure_fits.json"
const USER_FILE: String = "user://figure_fits.json"
const VERSION: int = 2

static var _standard: FigureFits = null
## Base poses of rigs sculpted in a T-pose (tools/rig/make_base_pose.gd): rig
## key to {"bones": local rotations of the standing figure, its hands
## gripping; "relaxed": the fingers of an empty hand}. Its own file, so the
## fitting room's saving never touches it.
const BASE_FILE: String = "res://data/private/base_poses.json"
static var _bases: Variant = null

var data: Dictionary = {}
## The file it is saved to ("" for one that is not saved).
var path: String = ""


func _init(p_data: Dictionary = {}, p_path: String = "") -> void:
	data = p_data
	path = p_path


## The fits of the file (read once, shared: the fitting room changes this one,
## so a match started afterwards uses them). Empty if there is no file.
static func standard() -> FigureFits:
	if _standard == null:
		var source: String = USER_FILE if FileAccess.file_exists(USER_FILE) else FILE
		var read: Variant = null
		if FileAccess.file_exists(source):
			var errors: PackedStringArray = PackedStringArray()
			read = DataFile.read_object(source, errors)
			for error: String in errors:
				push_error("FigureFits: %s" % error)
		var target: String = USER_FILE if OS.has_feature("template") else FILE
		_standard = FigureFits.new(read if read is Dictionary else {}, target)
	return _standard


## Writes the file; the error, or "".
func save() -> String:
	if path == "":
		return ""
	data["version"] = VERSION
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return "Cannot write %s (%s)." % [path, error_string(FileAccess.get_open_error())]
	file.store_string(JSON.stringify(data, "\t", false))
	file.close()
	return ""


## A copy of the data (undo).
func snapshot() -> Dictionary:
	return data.duplicate(true)


func restore(copy: Dictionary) -> void:
	data = copy.duplicate(true)


# --- Figure poses --------------------------------------------------------------


## Whether the pose has a record of marks at all (else its 020 markers stand in).
func has_figure(figure: String) -> bool:
	return _figures().has(figure)


## A hand or sheath mark (GripMarks.FIGURE_MARKS) of the pose, or null.
func mark(figure: String, name_: String) -> GripMarks.Hand:
	return GripMarks.Hand.read(_figure(figure).get(name_))


## Sets a mark; null removes it (an unmarked hand holds nothing).
func set_mark(figure: String, name_: String, hand: GripMarks.Hand) -> void:
	var record: Dictionary = _figure(figure, true)
	if hand == null:
		record.erase(name_)
	else:
		record[name_] = hand.write()


## The hand the pose names as the main one, or "".
func main_hand(figure: String) -> String:
	return String(_figure(figure).get("main", ""))


func set_main_hand(figure: String, hand: String) -> void:
	if hand == "":
		_figure(figure, true).erase("main")
	else:
		_figure(figure, true)["main"] = hand


## Whether the pose is pinned to the item (by id or kind).
func is_pinned(figure: String, item_id: StringName, kind: String) -> bool:
	return _listed(figure, "pins", item_id, kind)


## Whether the owner marked that the pose cannot hold the item (by id or kind).
func cannot_hold(figure: String, item_id: StringName, kind: String) -> bool:
	return _listed(figure, "cannot", item_id, kind)


## Adds or removes `id` (an item id or a kind) in the pose's "pins" or "cannot".
func set_listed(figure: String, list_name: String, id: String, on: bool) -> void:
	var list: Array = _figure(figure, true).get_or_add(list_name, [])
	list.erase(id)
	if on:
		list.append(id)


func listed(figure: String, list_name: String) -> Array:
	return _figure(figure).get(list_name, [])


## The nudge on top of the clipped item on this pose, or null.
func nudge(figure: String, item_id: StringName) -> Variant:
	var fit: Variant = _figure(figure).get("nudges", {}).get(String(item_id))
	return from_fit(fit) if fit is Dictionary else null


func set_nudge(figure: String, item_id: StringName, transform: Variant) -> void:
	var nudges: Dictionary = _figure(figure, true).get_or_add("nudges", {})
	if transform is Transform3D and not (transform as Transform3D).is_equal_approx(Transform3D.IDENTITY):
		nudges[String(item_id)] = to_fit(transform)
	else:
		nudges.erase(String(item_id))


## The figure's size (a factor) and its height on the base (inches).
func size(figure: String) -> float:
	return float(_figure(figure).get("size", _old_figure(figure).get("size", 1.0)))


func lift(figure: String) -> float:
	return float(_figure(figure).get("lift", _old_figure(figure).get("lift", 0.0)))


func set_size(figure: String, value: float) -> void:
	_figure(figure, true)["size"] = value


func set_lift(figure: String, value: float) -> void:
	_figure(figure, true)["lift"] = value


## Copies the pose's hand and sheath marks (and its main hand) to `to`.
func copy_marks(from: String, to: String) -> void:
	var source: Dictionary = _figure(from)
	var target: Dictionary = _figure(to, true)
	for name_: String in GripMarks.FIGURE_MARKS + ["main"]:
		if source.has(name_):
			var value: Variant = source[name_]
			target[name_] = (value as Dictionary).duplicate(true) if value is Dictionary else value
		else:
			target.erase(name_)


# --- Weapons ---------------------------------------------------------------


## The weapon's grip marks (defaults, not `marked`, if none were set).
func grips(weapon: String) -> GripMarks.Grips:
	return GripMarks.Grips.read(_weapons().get(weapon))


func has_grips(weapon: String) -> bool:
	return grips(weapon).marked


## The weapon's raw record (the fitting room edits it).
func weapon_record(weapon: String, make: bool = false) -> Dictionary:
	var weapons: Dictionary = _weapons(make)
	return weapons.get_or_add(weapon, {}) if make else weapons.get(weapon, {})


## Sets one of the weapon's marks: a point or vector [x, y, z], a type, a
## number; null removes it.
func set_weapon_mark(weapon: String, name_: String, value: Variant) -> void:
	var record: Dictionary = weapon_record(weapon, true)
	if value == null:
		record.erase(name_)
	else:
		record[name_] = value


# --- Rigged figures (brief 020d) -------------------------------------------------


## The rig's saved socket record (raw; RigPosing.socket() reads it), or null.
func socket_record(rig: String, name_: String) -> Variant:
	return _rig(rig).get("sockets", {}).get(name_)


## Sets a socket (RigPosing.Socket); null removes it (the standard one is used).
func set_socket(rig: String, name_: String, value: RigPosing.Socket) -> void:
	var sockets: Dictionary = _rig(rig, true).get_or_add("sockets", {})
	if value == null:
		sockets.erase(name_)
	else:
		sockets[name_] = value.write()


## The rigged figure's size (a factor on its height for its base) and its
## height on the base (inches).
func rig_size(rig: String) -> float:
	return float(_rig(rig).get("size", 1.0))


func rig_lift(rig: String) -> float:
	return float(_rig(rig).get("lift", 0.0))


func set_rig_size(rig: String, value: float) -> void:
	_rig(rig, true)["size"] = value


func set_rig_lift(rig: String, value: float) -> void:
	_rig(rig, true)["lift"] = value


## How much bigger than their own size items are drawn on `rig` ("item_scale"
## of its "rigged" "figures" entry; owner feedback: a huge figure such as the
## Mechanized Heavy Infantry carries everything a little bigger).
func item_scale(rig: String) -> float:
	return float(_rig(rig).get("item_scale", 1.0))


# --- Poses and hand markers (brief 020e) -----------------------------------------


## The rig's pose for a PoseCategory (raw: "bones", "weapon", "shield"), or {}.
## The rig's base pose: the owner's (the fitting room's Base pose mode),
## else the generated one (BASE_FILE), else {} for a rig standing as sculpted.
func base_record(rig: String) -> Dictionary:
	var own: Dictionary = _rig(rig).get("base", {})
	return own if not own.is_empty() else base_poses().get(rig, {})


## Whether the owner has set the rig's base pose by hand.
func has_own_base(rig: String) -> bool:
	return not _rig(rig).get("base", {}).is_empty()


## Sets the rig's own base pose; {} goes back to the generated one.
func set_base(rig: String, record: Dictionary) -> void:
	if record.is_empty():
		_rig(rig, true).erase("base")
	else:
		_rig(rig, true)["base"] = record.duplicate(true)


## Every base pose (read once; reload_base_poses() reads the file again).
static func base_poses() -> Dictionary:
	if _bases == null:
		var errors: PackedStringArray = PackedStringArray()
		_bases = DataFile.read_object(BASE_FILE, errors) if FileAccess.file_exists(BASE_FILE) else {}
		if not _bases is Dictionary:
			_bases = {}
	return _bases


static func reload_base_poses() -> void:
	_bases = null


func pose_record(rig: String, category: String) -> Dictionary:
	return _rig(rig).get("poses", {}).get(category, {})


func has_pose(rig: String, category: String) -> bool:
	return not pose_record(rig, category).is_empty()


## Sets the rig's pose for `category`; {} removes it.
func set_pose(rig: String, category: String, record: Dictionary) -> void:
	var poses: Dictionary = _rig(rig, true).get_or_add("poses", {})
	if record.is_empty():
		poses.erase(category)
	else:
		poses[category] = record.duplicate(true)


## A category's hand marker (PoseCategory.RIGHT or LEFT) as set: a point
## (Vector3, inches in the category's frame), or null. A marker is only
## where the hand attaches; it has no direction.
func category_marker(category: String, side: String) -> Variant:
	var raw: Variant = _rigged().get("categories", {}).get(category, {}).get(side)
	if raw is Array and raw.size() == 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	if raw is Dictionary:
		var hand: GripMarks.Hand = GripMarks.Hand.read(raw)
		return hand.at if hand != null else null
	return null


func set_category_marker(category: String, side: String, point: Variant) -> void:
	var record: Dictionary = _rigged(true).get_or_add("categories", {}).get_or_add(category, {})
	if point is Vector3:
		var p: Vector3 = point
		record[side] = [snappedf(p.x, 0.0001), snappedf(p.y, 0.0001), snappedf(p.z, 0.0001)]
	else:
		record.erase(side)


## A weapon's fit into its category's frame (Transform3D, scale included), or null.
func weapon_fit(weapon: String) -> Variant:
	var raw: Variant = _rigged().get("weapon_fits", {}).get(weapon)
	return from_matrix(raw) if raw is Dictionary else null


func set_weapon_fit(weapon: String, transform: Variant) -> void:
	var fits: Dictionary = _rigged(true).get_or_add("weapon_fits", {})
	if transform is Transform3D:
		fits[weapon] = to_matrix(transform)
	else:
		fits.erase(weapon)


## Where an item riding on a category's weapon (a bayonet) sits in the
## category's frame (Transform3D), or null.
func attach_fit(category: String, item_id: String) -> Variant:
	var raw: Variant = _rigged().get("attach_fits", {}).get(category, {}).get(item_id)
	return from_matrix(raw) if raw is Dictionary else null


func set_attach_fit(category: String, item_id: String, transform: Variant) -> void:
	var record: Dictionary = _rigged(true).get_or_add("attach_fits", {}).get_or_add(category, {})
	if transform is Transform3D:
		record[item_id] = to_matrix(transform)
	else:
		record.erase(item_id)


func _rigged(make: bool = false) -> Dictionary:
	return data.get_or_add("rigged", {}) if make else data.get("rigged", {})


func _rig(rig: String, make: bool = false) -> Dictionary:
	if make:
		return _rigged(true).get_or_add("figures", {}).get_or_add(rig, {})
	return _rigged().get("figures", {}).get(rig, {})


# --- Settings -------------------------------------------------------------------


## How far the other hand may be beyond a two-handed weapon's reach.
func margin() -> float:
	return float(_grips().get("margin", GripMarks.MARGIN))


func set_margin(value: float) -> void:
	_grips(true)["margin"] = value


# --- Transforms -----------------------------------------------------------------


static func to_fit(transform: Transform3D) -> Dictionary:
	var euler: Vector3 = transform.basis.orthonormalized().get_euler()
	return {
		"position": [_round(transform.origin.x), _round(transform.origin.y), _round(transform.origin.z)],
		"rotation": [_round(rad_to_deg(euler.x)), _round(rad_to_deg(euler.y)), _round(rad_to_deg(euler.z))],
	}


static func from_fit(fit: Dictionary) -> Transform3D:
	var p: Array = fit.get("position", [0, 0, 0])
	var r: Array = fit.get("rotation", [0, 0, 0])
	var euler: Vector3 = Vector3(deg_to_rad(float(r[0])), deg_to_rad(float(r[1])), deg_to_rad(float(r[2])))
	return Transform3D(Basis.from_euler(euler), Vector3(float(p[0]), float(p[1]), float(p[2])))


## A transform with its scale: {"basis": [9 numbers, column by column], "origin": [x, y, z]}.
static func to_matrix(transform: Transform3D) -> Dictionary:
	var b: Basis = transform.basis
	var numbers: Array = []
	for column: Vector3 in [b.x, b.y, b.z]:
		numbers.append_array([_round(column.x), _round(column.y), _round(column.z)])
	var o: Vector3 = transform.origin
	return {"basis": numbers, "origin": [_round(o.x), _round(o.y), _round(o.z)]}


static func from_matrix(raw: Dictionary) -> Transform3D:
	var n: Array = raw.get("basis", [1, 0, 0, 0, 1, 0, 0, 0, 1])
	var o: Array = raw.get("origin", [0, 0, 0])
	if n.size() != 9 or o.size() != 3:
		return Transform3D.IDENTITY
	var b: Basis = Basis(Vector3(float(n[0]), float(n[1]), float(n[2])), Vector3(float(n[3]), float(n[4]), float(n[5])), Vector3(float(n[6]), float(n[7]), float(n[8])))
	return Transform3D(b, Vector3(float(o[0]), float(o[1]), float(o[2])))


static func _round(value: float) -> float:
	return snappedf(value, 0.0001)


# --- Records ------------------------------------------------------------------


func _listed(figure: String, list_name: String, item_id: StringName, kind: String) -> bool:
	var list: Array = _figure(figure).get(list_name, [])
	return list.has(String(item_id)) or (kind != "" and list.has(kind))


func _grips(make: bool = false) -> Dictionary:
	return data.get_or_add("grips", {}) if make else data.get("grips", {})


func _figures(make: bool = false) -> Dictionary:
	return _grips(make).get_or_add("figures", {}) if make else _grips().get("figures", {})


func _weapons(make: bool = false) -> Dictionary:
	return _grips(make).get_or_add("weapons", {}) if make else _grips().get("weapons", {})


func _figure(figure: String, make: bool = false) -> Dictionary:
	return _figures(true).get_or_add(figure, {}) if make else _figures().get(figure, {})


## The pose's 020b record (only its size and lift are still read).
func _old_figure(figure: String) -> Dictionary:
	return data.get("figures", {}).get(figure, {})

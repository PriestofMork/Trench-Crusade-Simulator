class_name FigureFits
extends RefCounted
## Brief 020b: the placements the owner made by hand in the fitting room,
## one private JSON file. Not part of the rules-data hash. For an item on a
## figure pose the most exact placement wins (ruling 3):
##   1. this figure pose, this item, this slot;
##   2. this figure pose, this kind of item (FigureChoice.KINDS), this slot;
##   3. the marker of the slot in the pose's setup scene (brief 020).
## Each item also has a grip (where its grip is, its true size) that applies
## on every figure, under the placement. A placement is in the figure's own
## space (its setup scene's root). The slot an item goes to can be chosen
## the same way (item, kind, then the item on every figure).
##
##   {"figures": {"Yeoman-2h-ranged": {"size": 1.0, "lift": 0.0, "hidden": ["bayonet"],
##        "unheld": ["heavy gun", "heavy_flamethrower"],
##        "items": {"rifle_id": {"at": {"RightHand": FIT}, "slots": {"sheathed": "Back"}}},
##        "kinds": {"rifle": {"at": {"RightHand": FIT}}}}},
##    "items": {"rifle_id": {"grip": FIT, "slots": {"drawn": "RightHand"}}}}
##   FIT: {"position": [x, y, z], "rotation": [x, y, z] (degrees), "scale": s}
##
## "unheld": kinds or item ids the figure pose cannot hold believably: they
## stay sheathed even when their set is drawn (the figure keeps the other
## set's weapon in hand if it has one).
## "poses": item id or kind to another pose of the same figure ("2h-ranged"),
## taken when that item is in the hands (a polearm held like a rifle).
## "figures" are keyed by the setup scene's file name without extension.
## Saved to FILE; an exported build cannot write there and saves to
## USER_FILE, which is read first when it exists.

const FILE: String = "res://data/private/figure_fits.json"
const USER_FILE: String = "user://figure_fits.json"

## Where a change counts (the fitting room's scope).
const ITEM: String = "item"
const KIND: String = "kind"
const EVERY: String = "every"
## Where an item's placement came from.
const MARKER: String = "marker"

static var _standard: FigureFits = null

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


# --- Reading -----------------------------------------------------------------


## The saved placement of `item_id` (of `kind`) in `slot` on `figure`, or
## null for the marker; with where it came from in `source[0]` if given.
func placement(figure: String, item_id: StringName, kind: String, slot: String, source: Array = []) -> Variant:
	var levels: Array = [[ITEM, String(item_id)], [KIND, kind]]
	for level: Array in levels:
		var fit: Variant = _entry(figure, level[0], level[1]).get("at", {}).get(slot)
		if fit is Dictionary:
			if source.size() > 0:
				source[0] = level[0]
			return from_fit(fit)
	if source.size() > 0:
		source[0] = MARKER
	return null


## The item's grip on every figure (identity if none was made).
func grip(item_id: StringName) -> Transform3D:
	var fit: Variant = _item(String(item_id)).get("grip")
	return from_fit(fit) if fit is Dictionary else Transform3D.IDENTITY


## The slot the owner chose for the item when it is drawn (`drawn`) or
## sheathed, or "": item on this figure, kind on this figure, then the item
## on every figure.
func chosen_slot(figure: String, item_id: StringName, kind: String, drawn: bool) -> String:
	var state: String = "drawn" if drawn else "sheathed"
	for record: Dictionary in [_entry(figure, ITEM, String(item_id)), _entry(figure, KIND, kind), _item(String(item_id))]:
		var slot: String = String(record.get("slots", {}).get(state, ""))
		if slot != "":
			return slot
	return ""


## The figure's size (a factor) and its height on the base (inches).
func size(figure: String) -> float:
	return float(_figure(figure).get("size", 1.0))


func lift(figure: String) -> float:
	return float(_figure(figure).get("lift", 0.0))


## Whether the item is not drawn on this figure (it is sculpted on the body).
func hidden(figure: String, item_id: StringName) -> bool:
	return (_figure(figure).get("hidden", []) as Array).has(String(item_id))


## Whether the figure pose cannot hold the item (by id or kind).
func is_unheld(figure: String, item_id: StringName, kind: String) -> bool:
	var list: Array = _figure(figure).get("unheld", [])
	return list.has(String(item_id)) or list.has(kind)


## The pose the figure takes instead of `figure` when the item (by id, then
## kind) is in its hands, or "".
func pose_for(figure: String, item_id: StringName, kind: String) -> String:
	var poses: Dictionary = _figure(figure).get("poses", {})
	return String(poses.get(String(item_id), poses.get(kind, "")))


func set_unheld(figure: String, id: String, on: bool) -> void:
	var list: Array = _figure(figure, true).get_or_add("unheld", [])
	list.erase(id)
	if on:
		list.append(id)


## Whether anything was placed for `kind` on `figure` (by kind or by an
## item of that kind among `item_kinds`: item id to kind).
func has_kind_placement(figure: String, kind: String, item_kinds: Dictionary) -> bool:
	if not (_entry(figure, KIND, kind).get("at", {}) as Dictionary).is_empty():
		return true
	for item_id: String in _figure(figure).get("items", {}):
		if item_kinds.get(item_id, "") == kind and not (_entry(figure, ITEM, item_id).get("at", {}) as Dictionary).is_empty():
			return true
	return false


# --- Changing -----------------------------------------------------------------


## Saves a placement for the item (`scope` ITEM, `id` the item) or its kind
## (KIND, `id` the kind) in `slot` on `figure`; null removes it.
func set_placement(figure: String, scope: String, id: String, slot: String, transform: Variant) -> void:
	var at: Dictionary = _entry(figure, scope, id, true).get_or_add("at", {})
	if transform is Transform3D:
		at[slot] = to_fit(transform)
	else:
		at.erase(slot)


func set_grip(item_id: StringName, transform: Transform3D) -> void:
	if transform.is_equal_approx(Transform3D.IDENTITY):
		_item(String(item_id), true).erase("grip")
	else:
		_item(String(item_id), true)["grip"] = to_fit(transform)


## Chooses the item's slot when drawn or sheathed, for `scope` (ITEM and
## KIND on `figure`, EVERY on every figure); "" forgets the choice.
func set_chosen_slot(figure: String, scope: String, id: String, drawn: bool, slot: String) -> void:
	var record: Dictionary = _item(id, true) if scope == EVERY else _entry(figure, scope, id, true)
	var slots: Dictionary = record.get_or_add("slots", {})
	if slot == "":
		slots.erase("drawn" if drawn else "sheathed")
	else:
		slots["drawn" if drawn else "sheathed"] = slot


func set_size(figure: String, value: float) -> void:
	_figure(figure, true)["size"] = value


func set_lift(figure: String, value: float) -> void:
	_figure(figure, true)["lift"] = value


func set_hidden(figure: String, item_id: StringName, on: bool) -> void:
	var list: Array = _figure(figure, true).get_or_add("hidden", [])
	list.erase(String(item_id))
	if on:
		list.append(String(item_id))


## Copies what `from` has saved for the item or kind (`scope`, `id`) to `to`.
func copy_entry(from: String, to: String, scope: String, id: String) -> void:
	var source: Dictionary = _entry(from, scope, id)
	var group: Dictionary = _figure(to, true).get_or_add("items" if scope == ITEM else "kinds", {})
	group[id] = source.duplicate(true)


# --- Transforms ---------------------------------------------------------------


static func to_fit(transform: Transform3D) -> Dictionary:
	var scale: Vector3 = transform.basis.get_scale()
	var euler: Vector3 = transform.basis.orthonormalized().get_euler()
	return {
		"position": [_round(transform.origin.x), _round(transform.origin.y), _round(transform.origin.z)],
		"rotation": [_round(rad_to_deg(euler.x)), _round(rad_to_deg(euler.y)), _round(rad_to_deg(euler.z))],
		"scale": _round((scale.x + scale.y + scale.z) / 3.0),
	}


static func from_fit(fit: Dictionary) -> Transform3D:
	var p: Array = fit.get("position", [0, 0, 0])
	var r: Array = fit.get("rotation", [0, 0, 0])
	var s: float = float(fit.get("scale", 1.0))
	var euler: Vector3 = Vector3(deg_to_rad(float(r[0])), deg_to_rad(float(r[1])), deg_to_rad(float(r[2])))
	return Transform3D(Basis.from_euler(euler).scaled(Vector3.ONE * s), Vector3(float(p[0]), float(p[1]), float(p[2])))


## The same placement on the other side of the figure (X mirrored); the
## item keeps its own handedness.
static func mirrored(transform: Transform3D) -> Transform3D:
	var flip: Basis = Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1))
	return Transform3D(flip * transform.basis * flip, Vector3(-transform.origin.x, transform.origin.y, transform.origin.z))


## The slot on the other side ("" for the back).
static func opposite(slot: String) -> String:
	var pairs: Dictionary[String, String] = {
		FigureChoice.RIGHT_HAND: FigureChoice.LEFT_HAND, FigureChoice.LEFT_HAND: FigureChoice.RIGHT_HAND,
		FigureChoice.RIGHT_HIP: FigureChoice.LEFT_HIP, FigureChoice.LEFT_HIP: FigureChoice.RIGHT_HIP,
	}
	return pairs.get(slot, "")


static func _round(value: float) -> float:
	return snappedf(value, 0.0001)


# --- Records ------------------------------------------------------------------


func _figure(figure: String, make: bool = false) -> Dictionary:
	var figures: Dictionary = data.get_or_add("figures", {}) if make else data.get("figures", {})
	return figures.get_or_add(figure, {}) if make else figures.get(figure, {})


func _entry(figure: String, scope: String, id: String, make: bool = false) -> Dictionary:
	var group_name: String = "items" if scope == ITEM else "kinds"
	var record: Dictionary = _figure(figure, make)
	var group: Dictionary = record.get_or_add(group_name, {}) if make else record.get(group_name, {})
	return group.get_or_add(id, {}) if make else group.get(id, {})


func _item(item_id: String, make: bool = false) -> Dictionary:
	var items: Dictionary = data.get_or_add("items", {}) if make else data.get("items", {})
	return items.get_or_add(item_id, {}) if make else items.get(item_id, {})

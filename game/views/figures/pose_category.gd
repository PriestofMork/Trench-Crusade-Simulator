class_name PoseCategory
extends RefCounted
## Brief 020e: the five kinds of hand-made pose a rigged figure has, the
## hand markers each kind shares across its weapons, and where a held weapon
## goes from the hands. Plain maths: drawing only.
##
## A category's markers live in its own frame, measured in inches: a point
## for the right hand and (two-handed) one for the left, nothing more: the
## hand attaches there (ArmIK.attach()) and turns freely. Each weapon has a
## fit: its scene's transform into that frame (its true size included), set
## by the owner. A pose keeps where the frame sits on the figure ("weapon";
## "off" for a one-handed item in the left hand), anchored at the right
## marker (anchor_of()), so the right hand keeps its weapon when the markers
## move.

const ONE_HANDED: String = "one_handed"
const POLE: String = "pole"
const BLADE: String = "blade"
const RANGED: String = "ranged"
const HEAVY: String = "heavy"
const ALL: Array[String] = [ONE_HANDED, POLE, BLADE, RANGED, HEAVY]
const NAMES: Dictionary[String, String] = {
	ONE_HANDED: "One-handed", POLE: "Two-handed melee: polearm, hammer", BLADE: "Two-handed melee: greatsword",
	RANGED: "Two-handed ranged", HEAVY: "Two-handed heavy ranged",
}
const RIGHT: String = "right"
const LEFT: String = "left"
## Pose record keys: the main and the off-hand frames.
const WEAPON_KEY: String = "weapon"
const OFF_KEY: String = "off"
## Shields: not a pose, but marked as a category is: one shared point (the
## "right" marker) that sits on the left forearm, each shield fitted onto it;
## a pose keeps where it sits on the forearm (SHIELD_KEY).
const SHIELD: String = "shield"
const SHIELD_KEY: String = "shield"
## The weapon whose 020c grip marks seed a category's markers.
const REFERENCE: Dictionary[String, String] = {
	ONE_HANDED: "Sword", POLE: "Polearm", BLADE: "Greatsword", RANGED: "Rifle", HEAVY: "Machine-Gun", SHIELD: "Trench-Shield",
}
## The category a FigureChoice kind is posed in.
static func of_kind(kind: String) -> String:
	match kind:
		FigureChoice.POLEARM:
			return POLE
		FigureChoice.TWO_HANDED_MELEE:
			return BLADE
		FigureChoice.RIFLE:
			return RANGED
		FigureChoice.HEAVY_GUN:
			return HEAVY
	return ONE_HANDED


## An item's category: the one models.json names for it ("pose"), else its kind's.
## `id`: the library's id when it is not the item's (a faction's version).
static func of_item(item: Weapon, library: FigureLibrary, id: StringName = &"") -> String:
	var key: StringName = id if id != &"" else item.id
	var named: String = library.item_pose(key)
	if ALL.has(named):
		return named
	return of_kind(FigureChoice.kind_of(item, library.item_kind(key)))


## Whether a category's weapons are held in both hands.
static func two_handed(category: String) -> bool:
	return category == POLE or category == BLADE or category == RANGED or category == HEAVY


## The category's marker points, [right, left] (Vector3; left null when
## one-handed): the owner's, else from the reference weapon's 020c grip marks.
##
## `record`: a pose of this category; its own marker offsets ("markers":
## {"right": [x, y, z], ...}, in the category's frame) are added, so a model
## keeps its markers' places against the shared ones when those move.
static func points(fits: FigureFits, category: String, record: Dictionary = {}) -> Array:
	var seeded: Array[GripMarks.Hand] = _seed_markers(fits, category)
	var right: Variant = fits.category_marker(category, RIGHT)
	var result: Array = [right if right is Vector3 else seeded[0].at, null]
	if two_handed(category):
		var left: Variant = fits.category_marker(category, LEFT)
		result[1] = left if left is Vector3 else seeded[1].at
	result[0] = Vector3(result[0]) + marker_offset(record, RIGHT)
	if result[1] is Vector3:
		result[1] = Vector3(result[1]) + marker_offset(record, LEFT)
	return result


## A pose's own offset of a marker from the shared one (none: zero).
static func marker_offset(record: Dictionary, side: String) -> Vector3:
	var raw: Variant = record.get("markers", {}).get(side)
	return Vector3(raw[0], raw[1], raw[2]) if raw is Array and raw.size() == 3 else Vector3.ZERO


## Keeps `offset` as the pose's own offset of a marker.
static func set_marker_offset(record: Dictionary, side: String, offset: Vector3) -> void:
	var markers: Dictionary = record.get_or_add("markers", {})
	if offset.is_zero_approx():
		markers.erase(side)
	else:
		markers[side] = [snappedf(offset.x, 0.0001), snappedf(offset.y, 0.0001), snappedf(offset.z, 0.0001)]


## A weapon's fit into its category's frame: the owner's, else its 020c grip
## on the right marker, lined up as the reference weapon's.
static func weapon_fit(fits: FigureFits, weapon: String, category: String) -> Transform3D:
	var stored: Variant = fits.weapon_fit(weapon)
	if stored is Transform3D:
		return stored
	var seed: GripMarks.Hand = _seed_markers(fits, category)[0]
	var g: GripMarks.Grips = fits.grips(weapon)
	var way: Array[Vector3] = _way(g, category)
	var basis: Basis = GripMarks._frame(seed.pole, seed.front) * GripMarks._frame(way[0], way[1]).transposed()
	basis = basis.scaled(Vector3.ONE * g.size)
	return Transform3D(basis, points(fits, category)[0] - basis * g.grip)


## The category's frame in the skeleton's space before the owner placed it:
## the right marker in the right hand's grip (`right_hand`), turned as the
## hand is, and (`left_hand` not null) so the left marker points at the left
## hand. `k`: skeleton units per inch (item scale over the figure's scale).
static func default_frame(fits: FigureFits, category: String, right_hand: GripMarks.Hand, left_hand: GripMarks.Hand, k: float) -> Transform3D:
	var seed: GripMarks.Hand = _seed_markers(fits, category)[0]
	var p: Array = points(fits, category)
	var basis: Basis = GripMarks._frame(right_hand.pole, right_hand.front) * GripMarks._frame(seed.pole, seed.front).transposed()
	if left_hand != null and p[1] is Vector3:
		var was: Vector3 = basis * (Vector3(p[1]) - Vector3(p[0]))
		var want: Vector3 = left_hand.at - right_hand.at
		if was.length() > 0.000001 and want.length() > 0.000001 and was.normalized().dot(want.normalized()) > -0.999:
			basis = Basis(Quaternion(was.normalized(), want.normalized())) * basis
	basis = basis * k
	return Transform3D(basis, right_hand.at - basis * Vector3(p[0]))


## A weapon's own fit for the left hand, mirrored, is kept under its key
## and this (FigureFits.weapon_fit()).
const MIRRORED: String = "#mirrored"


## A weapon's fit in the left hand, mirrored along `axis`
## (FigureLibrary.item_mirror_axis()): the owner's own fit of the mirrored
## weapon, else its fit mirrored (off_mirror()). Zero axis: its fit.
static func left_fit(fits: FigureFits, weapon: String, category: String, axis: Vector3) -> Transform3D:
	if axis.is_zero_approx():
		return weapon_fit(fits, weapon, category)
	var stored: Variant = fits.weapon_fit(weapon + MIRRORED)
	if stored is Transform3D:
		return stored
	return weapon_fit(fits, weapon, category) * off_mirror(fits, weapon, axis)


## A one-handed item in the left hand, mirrored: in the weapon scene's own
## space, along `axis` (its side to side, FigureLibrary.item_mirror_axis())
## through its grip, so a symmetric weapon looks as it did and a one-sided
## one (the Tartarus Claws) is its mirror image. Zero: not mirrored.
static func off_mirror(fits: FigureFits, weapon: String, axis: Vector3) -> Transform3D:
	if axis.is_zero_approx():
		return Transform3D.IDENTITY
	var grip: Vector3 = fits.grips(weapon).grip
	var flip: Basis = Basis.from_scale(Vector3.ONE - 2.0 * axis.abs())
	return Transform3D(flip, grip - flip * grip)


## The frame a pose keeps under `key` (WEAPON_KEY, OFF_KEY), at `k`, or null.
static func frame_of(record: Dictionary, key: String, fits: FigureFits, category: String, k: float) -> Variant:
	if not record.get(key) is Dictionary:
		return null
	var anchor: Transform3D = FigureFits.from_matrix(record[key])
	var basis: Basis = anchor.basis.orthonormalized() * k
	var own: Dictionary = record if key == WEAPON_KEY else {}
	return Transform3D(basis, anchor.origin - basis * Vector3(points(fits, category, own)[0]))


## What a pose keeps of a frame: its turn, at the right marker (`record`:
## the pose, for its own marker offsets; the weapon's frame only).
static func anchor_of(frame: Transform3D, fits: FigureFits, category: String, record: Dictionary = {}) -> Transform3D:
	return Transform3D(frame.basis.orthonormalized(), frame * Vector3(points(fits, category, record)[0]))


## Where an item that rides on the category's weapon (models.json "attach":
## a bayonet) sits in the category's frame, its size included: the owner's,
## else on the left marker as it comes.
static func attach_fit(fits: FigureFits, category: String, item_id: String, key: String) -> Transform3D:
	var stored: Variant = fits.attach_fit(category, item_id)
	if stored is Transform3D:
		return stored
	var g: GripMarks.Grips = fits.grips(key)
	var p: Array = points(fits, category)
	var at: Vector3 = p[1] if p[1] is Vector3 else p[0]
	var basis: Basis = Basis() * g.size
	return Transform3D(basis, at - basis * g.grip)


## A held shield's frame (skeleton space) on the left forearm: the pose's
## (SHIELD_KEY, kept in the shield socket bone's space, anchored at the
## shield point), else the shield point on the shield socket.
static func shield_frame(skeleton: Skeleton3D, socket: RigPosing.Socket, fits: FigureFits, record: Dictionary, k: float) -> Transform3D:
	var bone: int = skeleton.find_bone(socket.bone)
	var forearm: Transform3D = RigPosing.global_pose(skeleton, bone) if bone != -1 else Transform3D.IDENTITY
	var stored: Variant = frame_of(record, SHIELD_KEY, fits, SHIELD, k)
	if stored is Transform3D:
		return forearm * stored
	var mark: GripMarks.Hand = RigPosing.posed(skeleton, socket)
	return default_frame(fits, SHIELD, mark, null, k) if mark != null else forearm


## The weapons moved in a pose without the hands ("nudge": slot WEAPON_KEY
## or OFF_KEY), in the category's frame, every weapon of it alike; else none.
static func nudge(record: Dictionary, slot: String) -> Transform3D:
	var raw: Variant = record.get("nudge", {}).get(slot)
	return FigureFits.from_matrix(raw) if raw is Dictionary and raw.has("basis") else Transform3D.IDENTITY


## Keeps `t` as the nudge in `record` (none: identity).
static func set_nudge(record: Dictionary, slot: String, t: Transform3D) -> void:
	var nudges: Dictionary = record.get_or_add("nudge", {})
	if t.is_equal_approx(Transform3D.IDENTITY):
		nudges.erase(slot)
	else:
		nudges[slot] = FigureFits.to_matrix(t)


## What a pose keeps of a shield frame (skeleton space) on its forearm.
static func shield_anchor(skeleton: Skeleton3D, socket: RigPosing.Socket, fits: FigureFits, frame: Transform3D) -> Transform3D:
	var bone: int = skeleton.find_bone(socket.bone)
	var forearm: Transform3D = RigPosing.global_pose(skeleton, bone) if bone != -1 else Transform3D.IDENTITY
	return anchor_of(forearm.affine_inverse() * frame, fits, SHIELD)


static func _seed_markers(fits: FigureFits, category: String) -> Array[GripMarks.Hand]:
	var g: GripMarks.Grips = fits.grips(REFERENCE.get(category, ""))
	var way: Array[Vector3] = _way(g, category)
	var right: GripMarks.Hand = GripMarks.Hand.new(g.grip * g.size, way[0], way[1])
	var left: GripMarks.Hand = null
	if two_handed(category):
		var line: Vector3 = g.direction(g.guessed_type())
		var at: Vector3 = g.support_at if g.has_support_at else (g.second if g.has_second else g.grip + line * 0.3)
		var front: Vector3 = g.front
		if _gun(category) and not g.support_over:
			# Under the barrel, the knuckles across it (as the old support grip had it).
			front = line.cross(g.front)
		left = GripMarks.Hand.new(at * g.size, line, front)
	return [right, left]


## The seed: a reference weapon's grips as directed hand marks (the right
## hand's way on it gives a new weapon's first fit and an unposed frame).
## The right hand's way on a weapon in its own space, [pole, front] (the
## line through the fist and the knuckles' way), as RigPosing.hold() has
## it: a gun's pistol grip runs through the fist, its barrel where the
## knuckles face; a blade or haft runs through the fist, its top forward.
static func _way(g: GripMarks.Grips, category: String) -> Array[Vector3]:
	if _gun(category):
		return [g.front, g.direction(GripMarks.RANGED)]
	if two_handed(category):
		return [g.direction(GripMarks.TWO), g.front]
	return [g.axis, g.front]


static func _gun(category: String) -> bool:
	return category == RANGED or category == HEAVY

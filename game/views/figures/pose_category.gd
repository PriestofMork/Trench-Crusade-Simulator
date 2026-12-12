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
## The weapon whose 020c grip marks seed a category's markers.
const REFERENCE: Dictionary[String, String] = {
	ONE_HANDED: "Sword", POLE: "Polearm", BLADE: "Greatsword", RANGED: "Rifle", HEAVY: "Machine-Gun",
}
## Finger poses a pose starts with (RigPosing.HAND_POSES), by category.
const HAND_POSES: Dictionary[String, Array] = {
	ONE_HANDED: [RigPosing.FIST, ""], POLE: [RigPosing.FIST, RigPosing.FIST], BLADE: [RigPosing.FIST, RigPosing.FIST],
	RANGED: [RigPosing.PISTOL_GRIP, RigPosing.SUPPORT_PALM], HEAVY: [RigPosing.PISTOL_GRIP, RigPosing.FIST],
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
static func of_item(item: Weapon, library: FigureLibrary) -> String:
	var named: String = library.item_pose(item.id)
	if ALL.has(named):
		return named
	return of_kind(FigureChoice.kind_of(item, library.item_kind(item.id)))


## Whether a category's weapons are held in both hands.
static func two_handed(category: String) -> bool:
	return category != ONE_HANDED


## The category's marker points, [right, left] (Vector3; left null when
## one-handed): the owner's, else from the reference weapon's 020c grip marks.
static func points(fits: FigureFits, category: String) -> Array:
	var seeded: Array[GripMarks.Hand] = _seed_markers(fits, category)
	var right: Variant = fits.category_marker(category, RIGHT)
	var result: Array = [right if right is Vector3 else seeded[0].at, null]
	if two_handed(category):
		var left: Variant = fits.category_marker(category, LEFT)
		result[1] = left if left is Vector3 else seeded[1].at
	return result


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


## The frame a pose keeps under `key` (WEAPON_KEY, OFF_KEY), at `k`, or null.
static func frame_of(record: Dictionary, key: String, fits: FigureFits, category: String, k: float) -> Variant:
	if not record.get(key) is Dictionary:
		return null
	var anchor: Transform3D = FigureFits.from_matrix(record[key])
	var basis: Basis = anchor.basis.orthonormalized() * k
	return Transform3D(basis, anchor.origin - basis * Vector3(points(fits, category)[0]))


## What a pose keeps of a frame: its turn, at the right marker.
static func anchor_of(frame: Transform3D, fits: FigureFits, category: String) -> Transform3D:
	return Transform3D(frame.basis.orthonormalized(), frame * Vector3(points(fits, category)[0]))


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

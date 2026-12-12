class_name GripMarks
extends RefCounted
## Brief 020c: the marks that clip weapons into hands. A figure pose has
## hand and sheath marks (Hand: a point, a vector through it, and a front
## arrow). A weapon is one of three types, each with a grip point and a
## front arrow:
##   ONE (one-handed): sits in one hand, its axis (a vector) along the
##       hand's vector, its front towards the hand's front.
##   TWO (two-handed): starts at its grip in the main hand and runs through
##       its second point, which the other hand holds (or anywhere between).
##   RANGED (two-handed ranged): the pistol grip in the main hand, the barrel
##       (from its back point to its front point) through the other hand,
##       which holds it anywhere between the two.
## Both two-handed types are rolled so their front faces the main hand's
## front as nearly as they can. How far the other hand is off the part it
## may hold is the gap. Plain maths, no meshes: drawing only.
##
## Saved as plain dictionaries (FigureFits):
##   hand: {"at": [x, y, z], "pole": [x, y, z], "front": [x, y, z]}
##   weapon: {"type": "one" | "two" | "ranged", "grip": P, "front": V,
##            "axis": V (one), "second": P (two: the other hand; ranged: the
##            barrel's front), "barrel": P (ranged: the barrel's back),
##            "sling": P, "size": s, "support_at": P (two: where the support
##            hand's middle goes, when the grip has one set place for it)}
## Every point a hand takes ("grip", "support_at") is the middle of that
## hand (owner rule), not the edge of the fist.

## The hand slots and the sheath marks of a pose.
const RIGHT_HAND: String = "RightHand"
const LEFT_HAND: String = "LeftHand"
const BACK: String = "Back"
const SHIELD_BACK: String = "ShieldBack"
const LEFT_HIP: String = "LeftHip"
const RIGHT_HIP: String = "RightHip"
const HANDS: Array[String] = [RIGHT_HAND, LEFT_HAND]
const FIGURE_MARKS: Array[String] = [RIGHT_HAND, LEFT_HAND, BACK, SHIELD_BACK, LEFT_HIP, RIGHT_HIP]
## The weapon types.
const ONE: String = "one"
const TWO: String = "two"
const RANGED: String = "ranged"
const TYPES: Array[String] = [ONE, TWO, RANGED]
## The weapon marks.
const GRIP: String = "grip"
const AXIS: String = "axis"
const FRONT: String = "front"
const SECOND: String = "second"
const BARREL: String = "barrel"
const SLING: String = "sling"
const WEAPON_MARKS: Array[String] = [GRIP, AXIS, FRONT, SECOND, BARREL, SLING]
## How far the other hand may be off its part by default (inches).
const MARGIN: float = 0.3


## A hand or sheath mark, in the figure's space.
class Hand:
	var at: Vector3 = Vector3.ZERO
	## The vector through the hand (the way a stick lies in the fist).
	var pole: Vector3 = Vector3.UP
	var front: Vector3 = Vector3.BACK

	func _init(p_at: Vector3 = Vector3.ZERO, p_pole: Vector3 = Vector3.UP, p_front: Vector3 = Vector3(0, 0, 1)) -> void:
		at = p_at
		pole = p_pole.normalized() if p_pole.length() > 0.000001 else Vector3.UP
		front = p_front.normalized()

	static func read(raw: Variant) -> Hand:
		if not raw is Dictionary:
			return null
		var d: Dictionary = raw
		return Hand.new(GripMarks.vec(d.get("at")), GripMarks.vec(d.get("pole"), Vector3.UP), GripMarks.vec(d.get("front"), Vector3(0, 0, 1)))

	func write() -> Dictionary:
		return {"at": GripMarks.arr(at), "pole": GripMarks.arr(pole), "front": GripMarks.arr(front)}

	## The same mark on the other side of the figure (X mirrored).
	func mirrored() -> Hand:
		var flip: Vector3 = Vector3(-1, 1, 1)
		return Hand.new(at * flip, pole * flip, front * flip)


## A weapon's marks, in the weapon scene's own space.
class Grips:
	## ONE, TWO or RANGED; "" if not set (the item decides: type_for()).
	var type: String = ""
	var grip: Vector3 = Vector3.ZERO
	## The handle's direction (one-handed; the others run grip to second).
	var axis: Vector3 = Vector3.UP
	var front: Vector3 = Vector3(0, 0, 1)
	var has_second: bool = false
	## The support hand's set place (its middle), if the grip has one.
	var has_support_at: bool = false
	var support_at: Vector3 = Vector3.ZERO
	var second: Vector3 = Vector3.ZERO
	var has_barrel: bool = false
	var barrel: Vector3 = Vector3.ZERO
	var has_sling: bool = false
	var sling: Vector3 = Vector3.ZERO
	## The weapon's true size (a factor on its scene).
	var size: float = 1.0
	## Whether its grip was marked (false: the defaults above).
	var marked: bool = false
	## A gun without a pistol grip: the main hand wraps the stock's wrist,
	## along the wood, instead of a handle across it.
	var stock: bool = false
	## The support hand takes its part from above, a handle on top gripped
	## from the side, instead of cradling it from below.
	var support_over: bool = false

	static func read(raw: Variant) -> Grips:
		var g: Grips = Grips.new()
		if not raw is Dictionary:
			return g
		var d: Dictionary = raw
		g.type = String(d.get("type", ""))
		g.size = float(d.get("size", 1.0))
		g.marked = d.has(GripMarks.GRIP)
		g.grip = GripMarks.vec(d.get(GripMarks.GRIP))
		g.axis = GripMarks.vec(d.get(GripMarks.AXIS), Vector3.UP).normalized()
		g.front = GripMarks.vec(d.get(GripMarks.FRONT), Vector3(0, 0, 1)).normalized()
		g.has_second = d.has(GripMarks.SECOND)
		g.second = GripMarks.vec(d.get(GripMarks.SECOND))
		g.has_barrel = d.has(GripMarks.BARREL)
		g.barrel = GripMarks.vec(d.get(GripMarks.BARREL))
		g.has_sling = d.has(GripMarks.SLING)
		g.sling = GripMarks.vec(d.get(GripMarks.SLING))
		g.stock = bool(d.get("stock", false))
		g.support_over = String(d.get("support", "")) == "over"
		g.has_support_at = d.has("support_at")
		g.support_at = GripMarks.vec(d.get("support_at"))
		return g

	## Where it hangs when sheathed: the sling point, else the grip.
	func sling_point() -> Vector3:
		return sling if has_sling else grip

	## The type it is clipped as: its own, else from the item's hands and
	## whether it is ranged.
	func type_for(hands: int, ranged: bool) -> String:
		if TYPES.has(type):
			return type
		if hands < 2:
			return ONE
		return RANGED if ranged and has_barrel else TWO

	## Its type, else a guess from its marks (for drawing).
	func guessed_type() -> String:
		if TYPES.has(type):
			return type
		return RANGED if has_barrel else (TWO if has_second else ONE)

	## The part the other hand holds, for `kind` (TWO or RANGED): its back
	## and its front point (the same for TWO: the grip, then the second point).
	func held_from(kind: String) -> Vector3:
		return barrel if kind == RANGED and has_barrel else grip

	## The direction from the grip towards the far end: along the held part
	## (the barrel for RANGED), else the axis.
	func direction(kind: String = TWO) -> Vector3:
		if kind != ONE and has_second:
			var d: Vector3 = second - held_from(kind)
			if d.length() > 0.000001:
				return d.normalized()
		return axis

## One clipped weapon: where it goes (the weapon scene's transform in the
## figure's space, its size included) and the gap of the second hand
## (0 for one hand).
class Clip:
	var transform: Transform3D = Transform3D.IDENTITY
	var gap: float = 0.0
	## The hand holding the grip: RIGHT_HAND or LEFT_HAND ("" for one hand).
	var main_hand: String = ""

	func _init(p_transform: Transform3D = Transform3D.IDENTITY, p_gap: float = 0.0) -> void:
		transform = p_transform
		gap = p_gap


# --- Clipping ---------------------------------------------------------------


## One hand: the grip on the hand's point, the axis along its vector, the
## front towards its front (a two-handed weapon in one hand: the far end
## along the vector). `scale`: the weapon's size in the figure's units
## (Grips.size over the figure's size; -1 for Grips.size).
static func one_hand(hand: Hand, grips: Grips, scale: float = -1.0) -> Clip:
	return Clip.new(_lay(hand, grips.grip, grips, _scale(grips, scale)))


## Sheathed: the sling point on the mark, the same way.
static func sheathed(mark: Hand, grips: Grips, scale: float = -1.0) -> Clip:
	return Clip.new(_lay(mark, grips.sling_point(), grips, _scale(grips, scale)))


## Two hands (`kind` TWO or RANGED): the grip in `main`, the held part
## (the line from held_from() to the second point) running through `other`,
## rolled so the weapon's front faces the main hand's front as nearly as it
## can. The gap: how far the other hand is off the held part.
static func two_hands(main: Hand, other: Hand, grips: Grips, kind: String = TWO, scale: float = -1.0) -> Clip:
	var s: float = _scale(grips, scale)
	var d: Vector3 = grips.direction(kind)
	var to_back: Vector3 = grips.held_from(kind) - grips.grip
	var offset: Vector3 = (to_back - d * d.dot(to_back)) * s
	var height: float = offset.length()
	var between: Vector3 = other.at - main.at
	var distance: float = between.length()
	var gap: float = maxf(0.0, height - distance)
	var along: float = sqrt(maxf(distance * distance - height * height, 0.0))
	if grips.has_second:
		var low: float = d.dot(to_back) * s
		var high: float = d.dot(grips.second - grips.grip) * s
		gap += maxf(0.0, low - along) + maxf(0.0, along - high)
	# In the weapon: X along the held part, Y towards it (else the front).
	var weapon_frame: Basis = _frame(d, offset if height > 0.000001 else grips.front)
	# In the figure: the plane through both hands and the main hand's front
	# (turned by the angle from the weapon's front to its barrel), X tilted
	# in it so the held part meets the other hand.
	var e1: Vector3 = between / distance if distance > 0.000001 else Vector3.FORWARD
	var e2: Vector3 = _frame(e1, main.front).y
	var front_square: Vector3 = grips.front - d * d.dot(grips.front)
	if height > 0.000001 and front_square.length() > 0.000001:
		e2 = e2.rotated(e1, front_square.signed_angle_to(offset, d))
	var angle: float = atan2(height, along)
	var x_world: Vector3 = e1 * cos(angle) - e2 * sin(angle)
	var y_world: Vector3 = e1 * sin(angle) + e2 * cos(angle)
	var basis: Basis = _frame(x_world, y_world) * weapon_frame.transposed() * s
	return Clip.new(Transform3D(basis, main.at - basis * grips.grip), gap)


## Both hands, the main one being `named` (the pose's choice), else the
## right hand.
static func both_hands(right: Hand, left: Hand, grips: Grips, kind: String = TWO, named: String = "", scale: float = -1.0) -> Clip:
	var main_hand: String = LEFT_HAND if named == LEFT_HAND else RIGHT_HAND
	var clip: Clip = two_hands(right, left, grips, kind, scale) if main_hand == RIGHT_HAND else two_hands(left, right, grips, kind, scale)
	clip.main_hand = main_hand
	return clip


# --- Helpers -------------------------------------------------------------------


static func _scale(grips: Grips, scale: float) -> float:
	return grips.size if scale < 0.0 else scale


## The weapon's `point` on the mark, its axis along the mark's vector and its
## front towards the mark's front.
static func _lay(mark: Hand, point: Vector3, grips: Grips, s: float) -> Transform3D:
	var basis: Basis = _frame(mark.pole, mark.front) * _frame(grips.axis if grips.type == ONE else grips.direction(RANGED), grips.front).transposed() * s
	return Transform3D(basis, mark.at - basis * point)


## An orthonormal frame: X along `a`, Y towards `b` (square to X).
static func _frame(a: Vector3, b: Vector3) -> Basis:
	var x: Vector3 = a.normalized() if a.length() > 0.000001 else Vector3.RIGHT
	var y: Vector3 = b - x * x.dot(b)
	if y.length() < 0.000001:
		y = x.cross(Vector3.FORWARD if absf(x.dot(Vector3.UP)) > 0.9 else Vector3.UP)
	y = y.normalized()
	return Basis(x, y, x.cross(y))


static func vec(raw: Variant, fallback: Vector3 = Vector3.ZERO) -> Vector3:
	if raw is Array and (raw as Array).size() == 3:
		return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))
	return fallback


static func arr(v: Vector3) -> Array:
	return [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]

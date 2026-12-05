class_name GripMarks
extends RefCounted
## Brief 020c: the marks that clip weapons into hands. A figure pose has
## hand and sheath marks (Hand: a point, an optional pole through it, and a
## front arrow); a weapon has grip marks (Grips: a main grip pole with an up
## arrow, an optional support grip, or one staff with a hold point, and a
## sling point). The functions here line the marks up and say how far a
## hand is from its grip (the gap, in the figure's units). Plain maths, no
## meshes: drawing only.
##
## Saved as plain dictionaries (FigureFits):
##   hand: {"at": [x, y, z], "pole": [x, y, z] (absent: a point), "front": [x, y, z]}
##   grips: {"main": {"from": P, "to": P}, "up": P, "support": {"from": P, "to": P},
##           "staff": {"from": P, "to": P}, "hold": P, "sling": P, "size": s}
## A pole's "from" is its lower end as held (pommel, butt), "to" the end
## towards the blade or barrel; a support given as one point has from = to.

## The hand slots and the sheath marks of a pose.
const RIGHT_HAND: String = "RightHand"
const LEFT_HAND: String = "LeftHand"
const BACK: String = "Back"
const SHIELD_BACK: String = "ShieldBack"
const LEFT_HIP: String = "LeftHip"
const RIGHT_HIP: String = "RightHip"
const HANDS: Array[String] = [RIGHT_HAND, LEFT_HAND]
const FIGURE_MARKS: Array[String] = [RIGHT_HAND, LEFT_HAND, BACK, SHIELD_BACK, LEFT_HIP, RIGHT_HIP]
## The weapon marks (the fitting room's names for them).
const MAIN: String = "main"
const SUPPORT: String = "support"
const STAFF: String = "staff"
const HOLD: String = "hold"
const SLING: String = "sling"
const WEAPON_MARKS: Array[String] = [MAIN, SUPPORT, STAFF, HOLD, SLING]
## How far a support grip may end from its hand by default (inches).
const MARGIN: float = 0.3
## Samples along a support pole when looking for the best spot.
const SAMPLES: int = 64


## A hand or sheath mark, in the figure's space.
class Hand:
	var at: Vector3 = Vector3.ZERO
	## Along the pole; ZERO for a point.
	var pole: Vector3 = Vector3.ZERO
	var front: Vector3 = Vector3.FORWARD

	func _init(p_at: Vector3 = Vector3.ZERO, p_pole: Vector3 = Vector3.ZERO, p_front: Vector3 = Vector3(0, 0, 1)) -> void:
		at = p_at
		pole = p_pole.normalized()
		front = p_front.normalized()

	func is_point() -> bool:
		return pole == Vector3.ZERO

	static func read(raw: Variant) -> Hand:
		if not raw is Dictionary:
			return null
		var d: Dictionary = raw
		return Hand.new(GripMarks.vec(d.get("at")), GripMarks.vec(d.get("pole")), GripMarks.vec(d.get("front"), Vector3(0, 0, 1)))

	func write() -> Dictionary:
		var result: Dictionary = {"at": GripMarks.arr(at), "front": GripMarks.arr(front)}
		if not is_point():
			result["pole"] = GripMarks.arr(pole)
		return result

	## The same mark on the other side of the figure (X mirrored).
	func mirrored() -> Hand:
		var flip: Vector3 = Vector3(-1, 1, 1)
		return Hand.new(at * flip, pole * flip, front * flip)


## A weapon's grip marks, in the weapon scene's own space.
class Grips:
	var main_from: Vector3 = Vector3(0, -0.05, 0)
	var main_to: Vector3 = Vector3(0, 0.05, 0)
	var up: Vector3 = Vector3(0, 0, 1)
	var has_support: bool = false
	var support_from: Vector3 = Vector3.ZERO
	var support_to: Vector3 = Vector3.ZERO
	var has_staff: bool = false
	var staff_from: Vector3 = Vector3.ZERO
	var staff_to: Vector3 = Vector3.ZERO
	var hold: Vector3 = Vector3.ZERO
	var has_sling: bool = false
	var sling: Vector3 = Vector3.ZERO
	## The weapon's true size (a factor on its scene).
	var size: float = 1.0
	## Whether anything was marked (false: the defaults above).
	var marked: bool = false

	static func read(raw: Variant) -> Grips:
		var g: Grips = Grips.new()
		if not raw is Dictionary:
			return g
		var d: Dictionary = raw
		g.size = float(d.get("size", 1.0))
		g.up = GripMarks.vec(d.get("up"), Vector3(0, 0, 1))
		if d.get("main") is Dictionary:
			g.main_from = GripMarks.vec(d["main"].get("from"))
			g.main_to = GripMarks.vec(d["main"].get("to"))
			g.marked = true
		if d.get("support") is Dictionary:
			g.has_support = true
			g.support_from = GripMarks.vec(d["support"].get("from"))
			g.support_to = GripMarks.vec(d["support"].get("to"), g.support_from)
		if d.get("staff") is Dictionary:
			g.has_staff = true
			g.marked = true
			g.staff_from = GripMarks.vec(d["staff"].get("from"))
			g.staff_to = GripMarks.vec(d["staff"].get("to"))
			g.hold = GripMarks.vec(d.get("hold"), g.staff_from)
		if d.has("sling"):
			g.has_sling = true
			g.sling = GripMarks.vec(d.get("sling"))
		return g

	func main_middle() -> Vector3:
		return (main_from + main_to) / 2.0

	## Where it hangs when sheathed: the sling point, else the middle of the
	## main grip (the hold point of a staff).
	func sling_point() -> Vector3:
		if has_sling:
			return sling
		return hold if has_staff else main_middle()

	## The direction of its main pole (the staff's for a staff).
	func main_direction() -> Vector3:
		var d: Vector3 = (staff_to - staff_from) if has_staff else (main_to - main_from)
		return d.normalized() if d.length() > 0.00001 else Vector3.UP

	## Whether it needs both hands' marks to be held two-handed (has a
	## second grip).
	func two_grips() -> bool:
		return has_support or has_staff


## One clipped weapon: where it goes (the weapon scene's transform in the
## figure's space, its size included) and the gap of the second hand
## (0 for one hand).
class Clip:
	var transform: Transform3D = Transform3D.IDENTITY
	var gap: float = 0.0
	## The hand holding the main grip (or the hold point): RIGHT_HAND or LEFT_HAND.
	var main_hand: String = ""

	func _init(p_transform: Transform3D = Transform3D.IDENTITY, p_gap: float = 0.0) -> void:
		transform = p_transform
		gap = p_gap


# --- Clipping ---------------------------------------------------------------


## Ruling 1: one hand. With a pole, the main grip lies along the hand's pole
## through its middle and the weapon's up turns towards the hand's front;
## with a point, the points meet, the up faces the front and the grip stands
## as upright as it can. A staff is held at its hold point. `scale`: the
## weapon's size in the figure's units (Grips.size over the figure's size).
static func one_hand(hand: Hand, grips: Grips, scale: float = -1.0) -> Clip:
	var point: Vector3 = grips.hold if grips.has_staff else grips.main_middle()
	return Clip.new(_lay(hand, point, grips.main_direction(), grips.up, _scale(grips, scale)))


## Ruling 6: sheathed. The sling point on the mark, the main pole along
## the mark's pole, the up towards its front.
static func sheathed(mark: Hand, grips: Grips, scale: float = -1.0) -> Clip:
	return Clip.new(_lay(mark, grips.sling_point(), grips.main_direction(), grips.up, _scale(grips, scale)))


## Ruling 2 or 3: both hands. Two grips: the main grip in `main`, the
## weapon turned about it until the support grip is as near the other hand
## as it gets, the roll from the main hand's front. A staff: its line through
## both hands, the hold point at `main`, the other hand on the side with
## more staff. The gap: how far the second hand ends from its grip.
static func two_hands(main: Hand, other: Hand, grips: Grips, scale: float = -1.0) -> Clip:
	var s: float = _scale(grips, scale)
	var between: Vector3 = other.at - main.at
	var distance: float = between.length()
	if grips.has_staff:
		var to_end: float = (grips.staff_to - grips.hold).length() * s
		var from_end: float = (grips.staff_from - grips.hold).length() * s
		var along: Vector3 = grips.main_direction() if to_end >= from_end else -grips.main_direction()
		var reach: float = maxf(to_end, from_end)
		var basis: Basis = _turn(along, grips.up, between, main.front) * s
		return Clip.new(Transform3D(basis, main.at - basis * grips.hold), maxf(0.0, distance - reach))
	var grip: Vector3 = grips.main_middle()
	if not grips.has_support:
		return one_hand(main, grips, s)
	# The spot on the support grip whose distance from the main grip is
	# nearest the hands' distance.
	var best: Vector3 = grips.support_from
	var best_gap: float = INF
	for i: int in SAMPLES + 1:
		var spot: Vector3 = grips.support_from.lerp(grips.support_to, float(i) / SAMPLES)
		var gap: float = absf((spot - grip).length() * s - distance)
		if gap < best_gap - 0.000001:
			best_gap = gap
			best = spot
	var turned: Basis = _turn(best - grip, grips.up, between, main.front) * s
	return Clip.new(Transform3D(turned, main.at - turned * grip), best_gap)


## Both hands, the main one picked (ruling 2): `named` if the pose names
## one, else the hand whose pole lies best along the main grip once clipped
## (a hand given as a point is not the main one if the other has a pole);
## the right hand on a tie. A staff's hold point goes to the lower hand
## unless the pose names one (ruling 3).
static func both_hands(right: Hand, left: Hand, grips: Grips, named: String = "", scale: float = -1.0) -> Clip:
	var main_hand: String = named
	if main_hand == "":
		if grips.has_staff:
			main_hand = LEFT_HAND if left.at.y < right.at.y else RIGHT_HAND
		elif right.is_point() != left.is_point():
			main_hand = LEFT_HAND if right.is_point() else RIGHT_HAND
		else:
			var as_right: Clip = two_hands(right, left, grips, scale)
			var as_left: Clip = two_hands(left, right, grips, scale)
			var d: Vector3 = grips.main_direction()
			var right_fit: float = absf((as_right.transform.basis * d).normalized().dot(right.pole))
			var left_fit: float = absf((as_left.transform.basis * d).normalized().dot(left.pole))
			main_hand = LEFT_HAND if left_fit > right_fit + 0.001 else RIGHT_HAND
	var clip: Clip = two_hands(right, left, grips, scale) if main_hand == RIGHT_HAND else two_hands(left, right, grips, scale)
	clip.main_hand = main_hand
	return clip


## The hands' distance a weapon needs (for the Missing list): the main to
## the support grip, or a staff's reach from its hold point.
static func grip_distance(grips: Grips, scale: float = -1.0) -> float:
	var s: float = _scale(grips, scale)
	if grips.has_staff:
		return maxf((grips.staff_to - grips.hold).length(), (grips.staff_from - grips.hold).length()) * s
	if grips.has_support:
		return (grips.support_from.lerp(grips.support_to, 0.5) - grips.main_middle()).length() * s
	return 0.0


# --- Helpers -------------------------------------------------------------------


static func _scale(grips: Grips, scale: float) -> float:
	return grips.size if scale < 0.0 else scale


## The weapon's `point` on the mark, its `direction` along the mark's pole
## and its `up` towards the front; for a point mark the up faces the front
## and the direction stands as upright as it can.
static func _lay(mark: Hand, point: Vector3, direction: Vector3, up: Vector3, s: float) -> Transform3D:
	var basis: Basis
	if mark.is_point():
		basis = _turn(up, direction, mark.front, Vector3.UP)
	else:
		basis = _turn(direction, up, mark.pole, mark.front)
	basis = basis * s
	return Transform3D(basis, mark.at - basis * point)


## The turn that takes `a` along `to_a` and then rolls about it so `b`
## faces `to_b` as nearly as it can.
static func _turn(a: Vector3, b: Vector3, to_a: Vector3, to_b: Vector3) -> Basis:
	return _frame(to_a, to_b) * _frame(a, b).transposed()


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

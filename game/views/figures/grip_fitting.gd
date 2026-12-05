class_name GripFitting
extends RefCounted
## Brief 020c: which pose a figure takes for its drawn set and where each of
## its items goes, from the marks (GripMarks) and the owner's pins, "cannot
## hold" and nudges (FigureFits). Plain data in, plain data out: the
## figure's view builds the nodes. Drawing only.
##
## Ruling 4: a two-handed weapon is held only if the pose has both hands
## marked and the other hand is within the margin of its reach (and of its
## barrel, if ranged); a one-handed one needs a free marked hand. Ruling 5: of a unit's poses the
## one the owner pinned to a drawn item or kind wins, then the one holding
## the most weapons of the drawn set (then of the other set), then the
## smallest grip error, then the first.

## Later items at one sheath mark move out by this each.
const CARRY_STEP: float = 0.08


## One pose fitted to a loadout.
class Result:
	## The pose (its fits key) and its place in the unit's list.
	var key: String = ""
	var index: int = 0
	var pinned: bool = false
	## Weapons of the asked set in the hands (shields and other items not
	## counted), and weapons of the other set (when the asked one has none it
	## can hold).
	var held: int = 0
	var held_other: int = 0
	## The gaps of the held items' second hands, summed.
	var error: float = 0.0
	var placements: Array[FigureChoice.Placement] = []
	## Item index to its transform in the figure's space; an item with no
	## mark to go to has none and is not drawn.
	var frames: Dictionary[int, Transform3D] = {}
	## Item index to the gap of its second hand (held two-handed only).
	var gaps: Dictionary[int, float] = {}
	## Item index to the hand holding its main grip (held two-handed only).
	var main_hands: Dictionary[int, String] = {}
	## Items the pose cannot hold two-handed, with their gap (-1: a hand has
	## no mark; -2: the owner marked "cannot hold").
	var unheld: Dictionary[int, float] = {}

	## Whether it ranks before `other` (ruling 5).
	func better_than(other: Result) -> bool:
		if pinned != other.pinned:
			return pinned
		if held != other.held:
			return held > other.held
		if held_other != other.held_other:
			return held_other > other.held_other
		if not is_equal_approx(error, other.error):
			return error < other.error
		return index < other.index


## The best of the unit's poses (ruling 5). `keys`: the poses in the
## unit's order; `marks`: per pose, mark name to GripMarks.Hand. `kinds`,
## `grips`: per item. `melee`: the melee set is asked to be drawn. `small`:
## items that go on a hip whatever their size.
static func choose(
	fits: FigureFits, keys: Array[String], marks: Array[Dictionary], items: Array[Weapon], kinds: Array[String],
	grips: Array[GripMarks.Grips], melee: bool = false, small: Array[int] = []
) -> Result:
	var best: Result = null
	for i: int in keys.size():
		var result: Result = fit(fits, keys[i], marks[i], items, kinds, grips, melee, small)
		result.index = i
		if best == null or result.better_than(best):
			best = result
	return best


## One pose fitted to the loadout.
static func fit(
	fits: FigureFits, key: String, marks: Dictionary, items: Array[Weapon], kinds: Array[String],
	grips: Array[GripMarks.Grips], melee: bool = false, small: Array[int] = []
) -> Result:
	var result: Result = Result.new()
	result.key = key
	var figure_size: float = fits.size(key)
	var right: GripMarks.Hand = marks.get(GripMarks.RIGHT_HAND)
	var left: GripMarks.Hand = marks.get(GripMarks.LEFT_HAND)
	var hands: Array[String] = []
	if right != null:
		hands.append(FigureChoice.RIGHT_HAND)
	if left != null:
		hands.append(FigureChoice.LEFT_HAND)
	var both: Dictionary[int, GripMarks.Clip] = {}
	var unheld: Array[int] = []
	for i: int in items.size():
		var item: Weapon = items[i]
		if fits.cannot_hold(key, item.id, kinds[i]):
			result.unheld[i] = -2.0
		elif item.hands == 2 and not item.is_equipment():
			if right == null or left == null:
				result.unheld[i] = -1.0
			else:
				var clip: GripMarks.Clip = _two_handed(right, left, grips[i], item, fits.main_hand(key), grips[i].size / figure_size)
				if clip.gap > fits.margin():
					result.unheld[i] = clip.gap
				else:
					both[i] = clip
	unheld.assign(result.unheld.keys())
	var asked: bool = melee
	for placement: FigureChoice.Placement in FigureChoice.placements(items, hands, melee, small, unheld):
		var i: int = placement.index
		var scale: float = grips[i].size / figure_size
		var clip: GripMarks.Clip = null
		if placement.drawn:
			if both.has(i):
				clip = both[i]
				result.gaps[i] = clip.gap
				result.main_hands[i] = clip.main_hand
				result.error += clip.gap
			else:
				clip = GripMarks.one_hand(marks[placement.slot], grips[i], scale)
			if not items[i].is_equipment() and items[i].kind != Weapon.Kind.SHIELD:
				if FigureChoice.in_set(items[i], melee):
					result.held += 1
				else:
					result.held_other += 1
		else:
			var mark: GripMarks.Hand = sheath_mark(marks, placement.slot, placement.count)
			if mark != null:
				clip = GripMarks.sheathed(mark, grips[i], scale)
		if clip != null:
			var frame: Transform3D = clip.transform
			var nudge: Variant = fits.nudge(key, items[i].id)
			if nudge is Transform3D:
				frame = Transform3D((nudge as Transform3D).basis * frame.basis, frame.origin + (nudge as Transform3D).origin)
			result.frames[i] = frame
		result.placements.append(placement)
	for i: int in items.size():
		if fits.is_pinned(key, items[i].id, kinds[i]) and FigureChoice.in_set(items[i], asked):
			result.pinned = true
	return result


## Both hands on a two-handed weapon (types TWO and RANGED); one the owner
## typed ONE is held by the main hand alone.
static func _two_handed(right: GripMarks.Hand, left: GripMarks.Hand, grips: GripMarks.Grips, item: Weapon, named: String, scale: float) -> GripMarks.Clip:
	var kind: String = grips.type_for(item.hands, item.is_ranged())
	if kind != GripMarks.ONE:
		return GripMarks.both_hands(right, left, grips, kind, named, scale)
	var main: String = named if named != "" else GripMarks.RIGHT_HAND
	var clip: GripMarks.Clip = GripMarks.one_hand(left if main == GripMarks.LEFT_HAND else right, grips, scale)
	clip.main_hand = main
	return clip


## The mark a sheathed item in `slot` hangs at, the `count`-th there: the
## second on the back crosses the first (mirrored), later ones move out; a
## shield goes to the shield's back mark, else the back; a right hip with no
## mark is the left one mirrored. Null if there is none.
static func sheath_mark(marks: Dictionary, slot: String, count: int) -> GripMarks.Hand:
	var mark: GripMarks.Hand = marks.get(slot)
	if mark == null and slot == FigureChoice.SHIELD_BACK:
		mark = marks.get(GripMarks.BACK)
	if mark == null and slot == FigureChoice.RIGHT_HIP and marks.get(GripMarks.LEFT_HIP) != null:
		mark = (marks[GripMarks.LEFT_HIP] as GripMarks.Hand).mirrored()
	if mark == null and slot == FigureChoice.LEFT_HIP and marks.get(GripMarks.RIGHT_HIP) != null:
		mark = (marks[GripMarks.RIGHT_HIP] as GripMarks.Hand).mirrored()
	if mark == null:
		return null
	var steps: int = count
	if slot == FigureChoice.BACK:
		if count % 2 == 1:
			mark = mark.mirrored()
		steps = count / 2
	if steps > 0:
		var out: Vector3 = Vector3(mark.at.x, 0, mark.at.z)
		out = out.normalized() if out.length() > 0.001 else Vector3(0, 0, -1)
		mark = GripMarks.Hand.new(mark.at + out * CARRY_STEP * steps, mark.pole, mark.front)
	return mark

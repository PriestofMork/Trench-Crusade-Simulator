class_name FigureChoice
extends RefCounted
## Briefs 020, 020b and 020c: which of a figure's two sets is drawn, the
## kind of each item and the slot it goes to, from the tags of the items it
## carries. Which pose the figure takes is GripFitting's (brief 020c).
## Drawing only: the rules never ask this.
##
## A figure carries a ranged set and a melee set at once (ruling 1 of 020b):
## one is drawn (in the hands), the other sheathed (back and hips). Shields
## and HELD items belong to both; PISTOL weapons and items that are both
## MELEE and RANGED count for whichever set is drawn; grenades are always
## sheathed.

## The pose a unit has whatever it carries (models.json may name others freely).
const PLAIN: String = "plain"

## The slots an item can go to. The setup scenes have Marker3D nodes named
## RightHand, LeftHand, Back and Hip (the left hip); RightHip, when a scene
## has no marker of that name, is Hip mirrored. A shield sheathed goes to
## ShieldBack (brief 020c).
const RIGHT_HAND: String = "RightHand"
const LEFT_HAND: String = "LeftHand"
const BACK: String = "Back"
const LEFT_HIP: String = "LeftHip"
const RIGHT_HIP: String = "RightHip"
const SHIELD_BACK: String = "ShieldBack"
const SLOTS: Array[String] = [RIGHT_HAND, LEFT_HAND, BACK, SHIELD_BACK, LEFT_HIP, RIGHT_HIP]
## The left hip's marker name in the setup scenes (brief 020).
const HIP: String = "Hip"

## The kinds of item: a pin or "cannot hold" set for a kind counts for every
## item of that kind.
const PISTOL: String = "pistol"
const RIFLE: String = "rifle"
const HEAVY_GUN: String = "heavy gun"
const ONE_HANDED_MELEE: String = "one-handed melee"
const TWO_HANDED_MELEE: String = "two-handed melee"
const POLEARM: String = "polearm"
const SHIELD: String = "shield"
const CARRIED: String = "carried item"
const KINDS: Array[String] = [PISTOL, RIFLE, HEAVY_GUN, ONE_HANDED_MELEE, TWO_HANDED_MELEE, POLEARM, SHIELD, CARRIED]

const PISTOL_KEYWORD: StringName = &"pistol"
const HEAVY_KEYWORD: StringName = &"heavy"


## Where one item is drawn: its index in the item list, its slot, whether it
## is in the hands (drawn) or sheathed, and how many items were put in that
## slot before it (later ones are spread out).
class Placement:
	var index: int
	var slot: String
	var drawn: bool
	var count: int = 0

	func _init(p_index: int, p_slot: String, p_drawn: bool = true) -> void:
		index = p_index
		slot = p_slot
		drawn = p_drawn


## The kind of `item`; `named` is a kind the mapping file gives it ("" none).
static func kind_of(item: Weapon, named: String = "") -> String:
	if KINDS.has(named):
		return named
	if item.kind == Weapon.Kind.SHIELD:
		return SHIELD
	if item.has_keyword(PISTOL_KEYWORD):
		return PISTOL
	if item.has_kind(Weapon.Kind.RANGED) and not item.has_kind(Weapon.Kind.GRENADE):
		if item.hands < 2:
			return PISTOL
		return HEAVY_GUN if item.has_keyword(HEAVY_KEYWORD) else RIFLE
	if item.has_kind(Weapon.Kind.MELEE):
		return TWO_HANDED_MELEE if item.hands == 2 else ONE_HANDED_MELEE
	return CARRIED


## Whether `item` is in the melee set (`melee`) or the ranged set.
static func in_set(item: Weapon, melee: bool) -> bool:
	if item.has_kind(Weapon.Kind.GRENADE) or item.has_keyword(Weapon.GRENADE_KEYWORD):
		return false
	if _is_held(item):
		return true
	if item.has_keyword(PISTOL_KEYWORD) or (item.has_kind(Weapon.Kind.MELEE) and item.has_kind(Weapon.Kind.RANGED)):
		return true
	return item.has_kind(Weapon.Kind.MELEE) if melee else item.has_kind(Weapon.Kind.RANGED)


## Whether the melee set is drawn, `melee` asked for: the other set when the
## asked one has no weapon and the other has (a rifleman in melee keeps his
## rifle in his hands). `unheld`: the items (by index) the figure cannot hold
## (GripFitting); they are always sheathed.
static func drawn_melee(items: Array[Weapon], melee: bool, unheld: Array[int] = []) -> bool:
	if _main_weapon(items, melee, unheld) == -1 and _main_weapon(items, not melee, unheld) != -1:
		return not melee
	return melee


## The item (by index) in the right hand with the melee set drawn (`melee`)
## or the ranged one, or -1.
static func main_weapon(items: Array[Weapon], melee: bool = false, unheld: Array[int] = []) -> int:
	return _main_weapon(items, drawn_melee(items, melee, unheld), unheld)


## Where each of `items` goes (leave out those with no mesh first), the
## melee set drawn (`melee`) or the ranged one. In the hands: the drawn
## set's main weapon in the right hand (in the left, if the right has no
## mark, unless it is two-handed or there is a shield), then a shield or a
## second one-handed weapon, or else a HELD item in the left; a two-handed
## weapon takes both hands. Sheathed: the rest, on the back (two-handed,
## HELD; a shield on its own mark) or the hips (left first). `hands`: the
## hands the pose has marked; nothing goes in another. `small`: the items
## (by index) that go on a hip even if two-handed. `unheld`: items the pose
## cannot hold; they are always sheathed.
static func placements(
	items: Array[Weapon], hands: Array[String], melee: bool = false, small: Array[int] = [], unheld: Array[int] = []
) -> Array[Placement]:
	var drawn: bool = drawn_melee(items, melee, unheld)
	var result: Array[Placement] = []
	var left: Array[int] = []
	var in_hand: Array[int] = []
	for i: int in items.size():
		left.append(i)
		if in_set(items[i], drawn) and not unheld.has(i):
			in_hand.append(i)
	var main: int = _main_weapon(items, drawn, unheld)
	var both_hands: bool = false
	var main_hand: String = ""
	if main != -1 and hands.has(RIGHT_HAND):
		main_hand = RIGHT_HAND
	elif main != -1 and hands.has(LEFT_HAND) and items[main].hands < 2 \
			and not in_hand.any(func(i: int) -> bool: return items[i].kind == Weapon.Kind.SHIELD):
		# The right hand is not marked (it holds a sculpted weapon): the left
		# takes the main weapon. A shield is always worn, so it keeps the
		# left hand.
		main_hand = LEFT_HAND
	if main_hand != "":
		result.append(Placement.new(main, main_hand))
		left.erase(main)
		in_hand.erase(main)
		both_hands = items[main].hands == 2
	if hands.has(LEFT_HAND) and main_hand != LEFT_HAND:
		var left_item: int = _left_item(items, in_hand, both_hands)
		if left_item != -1:
			result.append(Placement.new(left_item, LEFT_HAND))
			left.erase(left_item)
	var hips: int = 0
	for i: int in left:
		var big: bool = items[i].hands == 2 or _is_held(items[i])
		var slot: String = SHIELD_BACK if items[i].kind == Weapon.Kind.SHIELD else BACK
		if not big or small.has(i):
			slot = LEFT_HIP if hips % 2 == 0 else RIGHT_HIP
			hips += 1
		result.append(Placement.new(i, slot, false))
	var counts: Dictionary[String, int] = {}
	for placement: Placement in result:
		placement.count = counts.get(placement.slot, 0)
		counts[placement.slot] = placement.count + 1
	result.sort_custom(func(a: Placement, b: Placement) -> bool: return a.index < b.index)
	return result


## The drawn set's main weapon: a two-handed one of its kind, else a
## one-handed one of its kind that is no pistol, else any weapon of the set
## (a pistol); -1 if the set has no weapon.
static func _main_weapon(items: Array[Weapon], melee: bool, unheld: Array[int] = []) -> int:
	var kind: Weapon.Kind = Weapon.Kind.MELEE if melee else Weapon.Kind.RANGED
	var best: int = -1
	var best_rank: int = 0
	for i: int in items.size():
		var item: Weapon = items[i]
		if item.is_equipment() or not in_set(item, melee) or unheld.has(i):
			continue
		var rank: int = 1
		if item.has_kind(kind) and not item.has_keyword(PISTOL_KEYWORD):
			rank = 3 if item.hands == 2 else 2
		if rank > best_rank:
			best = i
			best_rank = rank
	return best


## What the left hand holds, out of `candidates`, or -1. With a two-handed
## weapon in the hands (`both_hands`) nothing: a shield is sheathed.
static func _left_item(items: Array[Weapon], candidates: Array[int], both_hands: bool) -> int:
	if both_hands:
		return -1
	for i: int in candidates:
		if items[i].kind == Weapon.Kind.SHIELD:
			return i
	for i: int in candidates:
		if not items[i].is_equipment() and items[i].hands == 1:
			return i
	for i: int in candidates:
		if _is_held(items[i]):
			return i
	return -1


static func _is_held(item: Weapon) -> bool:
	return item.kind == Weapon.Kind.SHIELD or item.has_keyword(Weapon.SHIELD_KEYWORD)

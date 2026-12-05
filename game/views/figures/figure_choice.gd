class_name FigureChoice
extends RefCounted
## Briefs 020 and 020b: which pose a figure takes, which of its two sets is
## drawn, the kind of each item and the slot it goes to, from the tags of the
## items it carries. Drawing only: the rules never ask this.
##
## A figure carries a ranged set and a melee set at once (ruling 1 of 020b):
## one is drawn (in the hands), the other sheathed (back and hips). Shields
## and HELD items belong to both; PISTOL weapons and items that are both
## MELEE and RANGED count for whichever set is drawn; grenades are always
## sheathed. The pose follows the drawn set.

const PLAIN: String = "plain"
const MELEE_2H: String = "2h-melee"
const RANGED_2H: String = "2h-ranged"
const POSES: Array[String] = [PLAIN, RANGED_2H, MELEE_2H]

## The slots an item can go to. The setup scenes have Marker3D nodes named
## RightHand, LeftHand, Back and Hip (the left hip); RightHip, when a scene
## has no marker of that name, is Hip mirrored.
const RIGHT_HAND: String = "RightHand"
const LEFT_HAND: String = "LeftHand"
const BACK: String = "Back"
const LEFT_HIP: String = "LeftHip"
const RIGHT_HIP: String = "RightHip"
const SLOTS: Array[String] = [RIGHT_HAND, LEFT_HAND, BACK, LEFT_HIP, RIGHT_HIP]
## The left hip's marker name in the setup scenes (brief 020).
const HIP: String = "Hip"

## The kinds of item (ruling 3 of 020b): a placement made for a kind fits
## every item of that kind on that figure.
const PISTOL: String = "pistol"
const RIFLE: String = "rifle"
const HEAVY_GUN: String = "heavy gun"
const ONE_HANDED_MELEE: String = "one-handed melee"
const TWO_HANDED_MELEE: String = "two-handed melee"
const POLEARM: String = "polearm"
const SHIELD: String = "shield"
const CARRIED: String = "carried item"
const KINDS: Array[String] = [PISTOL, RIFLE, HEAVY_GUN, ONE_HANDED_MELEE, TWO_HANDED_MELEE, POLEARM, SHIELD, CARRIED]
## The kinds a pose is for (the list of placements still to make).
const POSE_KINDS: Dictionary[String, Array] = {
	PLAIN: [PISTOL, ONE_HANDED_MELEE, SHIELD, CARRIED],
	RANGED_2H: [RIFLE, HEAVY_GUN],
	MELEE_2H: [TWO_HANDED_MELEE, POLEARM],
}

const PISTOL_KEYWORD: StringName = &"pistol"
const HEAVY_KEYWORD: StringName = &"heavy"


## Where one item is drawn: its index in the item list, its slot, whether it
## is in the hands (drawn) or sheathed, and how many items were put in that
## slot before it (the marker fallback spreads them out).
class Placement:
	var index: int
	var slot: String
	var drawn: bool
	var count: int = 0

	func _init(p_index: int, p_slot: String, p_drawn: bool = true) -> void:
		index = p_index
		slot = p_slot
		drawn = p_drawn

	## Brief 020's name for it: the marker in the setup scene.
	var marker: String:
		get:
			return HIP if slot == LEFT_HIP else slot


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
## believably (FigureFits.is_unheld()); they are always sheathed.
static func drawn_melee(items: Array[Weapon], melee: bool, unheld: Array[int] = []) -> bool:
	if _main_weapon(items, melee, unheld) == -1 and _main_weapon(items, not melee, unheld) != -1:
		return not melee
	return melee


## The pose for a model carrying `items` with the melee set drawn (`melee`)
## or the ranged one: a two-handed weapon in the hands takes its pose.
static func pose(items: Array[Weapon], melee: bool = false, unheld: Array[int] = []) -> String:
	var drawn: bool = drawn_melee(items, melee, unheld)
	var main: int = _main_weapon(items, drawn, unheld)
	if main == -1 or items[main].hands != 2:
		return PLAIN
	return MELEE_2H if drawn else RANGED_2H


## The item (by index) in the right hand with the melee set drawn (`melee`)
## or the ranged one, or -1.
static func main_weapon(items: Array[Weapon], melee: bool = false, unheld: Array[int] = []) -> int:
	return _main_weapon(items, drawn_melee(items, melee, unheld), unheld)


## Where each of `items` goes (leave out those with no mesh first), the
## melee set drawn (`melee`) or the ranged one. In the hands: the drawn
## set's main weapon in the right hand (in the left, if the right holds a
## sculpted weapon, unless it is a two-handed gun or there is a shield), a shield, or a second one-handed
## weapon, or else a HELD item in the left. Sheathed: the rest, on the back
## (two-handed, shields, HELD) or the hips (left first). `hands`: the hand
## markers the figure has; a hand that holds a sculpted weapon has none, and
## nothing goes there. `small`: the items (by index) that go on a hip even
## if two-handed. `chosen`: slots the owner chose, by index:
## {"drawn": slot, "sheathed": slot}, either may be missing.
static func placements(
	items: Array[Weapon], hands: Array[String], melee: bool = false, small: Array[int] = [], chosen: Dictionary = {},
	unheld: Array[int] = []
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
	elif main != -1 and hands.has(LEFT_HAND) and (items[main].hands < 2 or not items[main].has_kind(Weapon.Kind.RANGED)) \
			and not in_hand.any(func(i: int) -> bool: return items[i].kind == Weapon.Kind.SHIELD):
		# The right hand holds a sculpted weapon: the left takes the main
		# weapon, a two-handed melee one in one hand; a two-handed gun stays
		# slung. A shield is always worn, so it keeps the left hand.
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
		var slot: String = BACK
		if not big or small.has(i):
			slot = LEFT_HIP if hips % 2 == 0 else RIGHT_HIP
			hips += 1
		result.append(Placement.new(i, slot, false))
	var counts: Dictionary[String, int] = {}
	for placement: Placement in result:
		var picked: Dictionary = chosen.get(placement.index, {})
		var slot: String = String(picked.get("drawn" if placement.drawn else "sheathed", ""))
		if SLOTS.has(slot):
			placement.slot = slot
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
## weapon in the right hand (`both_hands`) only a shield.
static func _left_item(items: Array[Weapon], candidates: Array[int], both_hands: bool) -> int:
	for i: int in candidates:
		if items[i].kind == Weapon.Kind.SHIELD:
			return i
	if both_hands:
		return -1
	for i: int in candidates:
		if not items[i].is_equipment() and items[i].hands == 1:
			return i
	for i: int in candidates:
		if _is_held(items[i]):
			return i
	return -1


static func _is_held(item: Weapon) -> bool:
	return item.kind == Weapon.Kind.SHIELD or item.has_keyword(Weapon.SHIELD_KEYWORD)

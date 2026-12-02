class_name FigureChoice
extends RefCounted
## Brief 020: which pose a figure takes and where its items are drawn, from
## the tags of the items it carries. Drawing only: the rules never ask this.

const PLAIN: String = "plain"
const MELEE_2H: String = "2h-melee"
const RANGED_2H: String = "2h-ranged"

## The names of the markers in a figure's setup scene.
const RIGHT_HAND: String = "RightHand"
const LEFT_HAND: String = "LeftHand"
const BACK: String = "Back"
const HIP: String = "Hip"


## Where one item is drawn: its index in the item list, and the marker.
class Placement:
	var index: int
	var marker: String

	func _init(p_index: int, p_marker: String) -> void:
		index = p_index
		marker = p_marker


## The pose for a model carrying `items`.
static func pose(items: Array[Weapon]) -> String:
	if _find_two_handed(items, Weapon.Kind.RANGED) != -1:
		return RANGED_2H
	if _find_two_handed(items, Weapon.Kind.MELEE) != -1:
		return MELEE_2H
	return PLAIN


## Where each of `items` goes (leave out those with no mesh first): the main
## weapon in the right hand; a shield, or a second one-handed weapon, or else
## a HELD item in the left; the rest on the back (two-handed, shields, HELD)
## or the hip. `hands`: the hand markers the figure has; a hand that holds a
## sculpted weapon has none, and nothing goes there. `small`: the items (by
## index) that go on the hip even if two-handed.
static func placements(items: Array[Weapon], hands: Array[String], small: Array[int] = []) -> Array[Placement]:
	var result: Array[Placement] = []
	var left: Array[int] = []
	for i: int in items.size():
		left.append(i)
	var main: int = _main_weapon(items)
	var both_hands: bool = false
	if hands.has(RIGHT_HAND) and main != -1:
		result.append(Placement.new(main, RIGHT_HAND))
		left.erase(main)
		both_hands = items[main].hands == 2
	if hands.has(LEFT_HAND):
		var left_item: int = _left_item(items, left, both_hands)
		if left_item != -1:
			result.append(Placement.new(left_item, LEFT_HAND))
			left.erase(left_item)
	for i: int in left:
		var big: bool = items[i].hands == 2 or _is_held(items[i])
		result.append(Placement.new(i, BACK if big and not small.has(i) else HIP))
	return result


## The weapon the pose is for, else the first weapon, or -1.
static func _main_weapon(items: Array[Weapon]) -> int:
	for kind: Weapon.Kind in [Weapon.Kind.RANGED, Weapon.Kind.MELEE]:
		var two_handed: int = _find_two_handed(items, kind)
		if two_handed != -1:
			return two_handed
	for i: int in items.size():
		if not items[i].is_equipment():
			return i
	return -1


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


static func _find_two_handed(items: Array[Weapon], kind: Weapon.Kind) -> int:
	for i: int in items.size():
		if items[i].hands == 2 and items[i].has_kind(kind):
			return i
	return -1

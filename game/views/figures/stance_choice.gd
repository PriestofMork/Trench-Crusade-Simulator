class_name StanceChoice
extends RefCounted
## Brief 020d, ruling 3: which stance a rigged figure takes for what it has
## in its hands. A stance is a one-frame pose on the standard skeleton, kept
## in the stance library (RigPosing). The table from what is held to the
## stance is data the owner can change (FigureFits "rigged" "stances"), and a
## pin on an item (or kind) wins over it. Drawing only.
##
## Table keys: the main hand's kind ("rifle"), or the main hand's and the
## off hand's kinds joined by "+" ("one-handed melee+shield"), which is
## looked up first. Kinds are FigureChoice's.

const UNARMED: String = "unarmed"
const PISTOL: String = "pistol"
const MELEE_1H: String = "melee_1h"
const MELEE_1H_SHIELD: String = "melee_1h_shield"
const PISTOL_MELEE: String = "pistol_melee"
const RIFLE: String = "rifle"
const HEAVY_HIP: String = "heavy_hip"
const TWO_HANDED: String = "two_handed"
const STANCES: Array[String] = [UNARMED, PISTOL, MELEE_1H, MELEE_1H_SHIELD, PISTOL_MELEE, RIFLE, HEAVY_HIP, TWO_HANDED]

## The standard table (the owner's entries are laid over it).
const TABLE: Dictionary[String, String] = {
	FigureChoice.PISTOL: PISTOL,
	FigureChoice.RIFLE: RIFLE,
	FigureChoice.HEAVY_GUN: HEAVY_HIP,
	FigureChoice.ONE_HANDED_MELEE: MELEE_1H,
	FigureChoice.TWO_HANDED_MELEE: TWO_HANDED,
	FigureChoice.POLEARM: TWO_HANDED,
	FigureChoice.SHIELD: MELEE_1H_SHIELD,
	FigureChoice.CARRIED: UNARMED,
	"one-handed melee+shield": MELEE_1H_SHIELD,
	"pistol+shield": MELEE_1H_SHIELD,
	"one-handed melee+pistol": PISTOL_MELEE,
	"pistol+one-handed melee": PISTOL_MELEE,
	"two-handed melee+shield": MELEE_1H_SHIELD,
}


## The stance for `main` and `off` in the hands (indexes into `items`, -1
## for an empty hand). `kinds`: per item. `table`: the owner's entries
## over TABLE. `pins`: item id or kind to stance; a pinned item in the
## hands wins (the main hand's first). `one_handed`: the main item is a
## two-handed weapon held in one hand (it takes the one-handed melee stance).
static func choose(
	items: Array[Weapon], kinds: Array[String], main: int, off: int,
	table: Dictionary = {}, pins: Dictionary = {}, one_handed: bool = false
) -> String:
	for i: int in [main, off]:
		if i == -1:
			continue
		for key: String in [String(items[i].id), kinds[i]]:
			if STANCES.has(String(pins.get(key, ""))):
				return String(pins[key])
	if main == -1:
		var alone_off: String = _look_up(kinds[off], table) if off != -1 else ""
		return alone_off if alone_off != "" else UNARMED
	var main_kind: String = FigureChoice.ONE_HANDED_MELEE if one_handed else kinds[main]
	if off != -1:
		var both: String = _look_up("%s+%s" % [main_kind, kinds[off]], table)
		if both != "":
			return both
	var alone: String = _look_up(main_kind, table)
	return alone if alone != "" else UNARMED


static func _look_up(key: String, table: Dictionary) -> String:
	if STANCES.has(String(table.get(key, ""))):
		return String(table[key])
	return TABLE.get(key, "")

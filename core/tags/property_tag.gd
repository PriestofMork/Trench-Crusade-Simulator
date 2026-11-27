class_name PropertyTag
extends RefCounted
## A tag that is a plain property of its item or unit rather than a rule of
## its own (brief 013b, ruling 4): an item's type (MELEE, RANGED(X), SHIELD,
## ARMOUR(X), EQUIPMENT), its hands (1-HANDED, 2-HANDED), a number (SHOOT
## ACTIONS(X), USES PER GAME(X)), or a unit's faction (NEW ANTIOCH) or rank
## (ELITE). Weapon.parse() and Unit.parse() read them into their fields.
## GRENADE is a keyword (GrenadeKeyword) that also sets the item's type.

enum Group { TYPE, HANDS, NUMBER, FACTION, RANK }

## What value it takes.
enum Value {
	NONE,
	## A whole number of at least 1: "SHOOT ACTIONS(2)".
	WHOLE,
	## A number of at least 0, fractions allowed: "RANGED(7.5)", "ARMOUR(0)".
	NUMBER,
}

var id: StringName
## As written in data and shown: "RANGED", "1-HANDED", "NEW ANTIOCH".
var label: String
var meaning: String
var group: Group
var value_kind: Value = Value.NONE


func _init(p_id: StringName, p_label: String, p_group: Group, p_meaning: String, p_value_kind: Value = Value.NONE) -> void:
	id = p_id
	label = p_label
	group = p_group
	meaning = p_meaning
	value_kind = p_value_kind


## "RANGED(24)", "RANGED(7.5)", "MELEE".
func text(value: Variant = null) -> String:
	if value_kind == Value.NONE or value == null:
		return label
	var number: float = float(value)
	var shown: String = str(int(number)) if number == floorf(number) else str(snappedf(number, 0.1))
	return "%s(%s)" % [label, shown]

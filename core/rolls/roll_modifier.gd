class_name RollModifier
extends RefCounted
## One entry of a roll's breakdown: plus or minus dice, more dice kept, a
## number added to the total after the dice, or a flag change. Made by
## modifier providers and roll choices, never inside the resolver.

## What the breakdown shows ("2 blood markers").
var label: String
## Plus (positive) or minus (negative) dice.
var dice: int = 0
## More (or fewer) dice kept: the roll's base size grows (2d6 becomes 3d6).
var kept: int = 0
## Added to the total after the dice are added up (negative: taken off).
var total: int = 0
## Whether this makes the roll risky.
var makes_risky: bool = false
## Id of the rule that made it, for tests and logs.
var source: StringName = &""


func _init(p_label: String, p_dice: int = 0, p_makes_risky: bool = false, p_source: StringName = &"") -> void:
	label = p_label
	dice = p_dice
	makes_risky = p_makes_risky
	source = p_source


## A modifier that changes how many dice are kept.
static func kept_dice(p_label: String, p_kept: int, p_source: StringName = &"") -> RollModifier:
	var modifier: RollModifier = RollModifier.new(p_label, 0, false, p_source)
	modifier.kept = p_kept
	return modifier


## A modifier added to the total after the dice.
static func to_total(p_label: String, p_total: int, p_source: StringName = &"") -> RollModifier:
	var modifier: RollModifier = RollModifier.new(p_label, 0, false, p_source)
	modifier.total = p_total
	return modifier

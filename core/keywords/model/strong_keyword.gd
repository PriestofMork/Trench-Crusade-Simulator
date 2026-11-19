class_name StrongKeyword
extends Keyword
## STRONG (ruling 19 of brief 010; a model keyword): it has NEGATE HEAVY, and
## may carry one two-handed melee weapon in one melee hand, unless the weapon
## is CUMBERSOME (Hands). Such a weapon is still the main-hand attack and
## goes first (ruling 20).


func _init() -> void:
	super(&"strong", "Strong", "Has NEGATE HEAVY. May carry one two-handed melee weapon in one hand, unless it is CUMBERSOME.",
		Value.NONE, Holder.MODEL)


func negated(_value: Variant) -> Array[StringName]:
	return [&"heavy"]


func one_handed_two_hander() -> bool:
	return true

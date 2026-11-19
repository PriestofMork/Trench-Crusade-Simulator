class_name IgnoreArmourKeyword
extends Keyword
## IGNORE ARMOUR (ruling 2 of brief 010): the target's Armour counts as 0.
## Read by ArmourModifier.


func _init() -> void:
	super(&"ignore_armour", "Ignore Armour", "The target's Armour counts as 0.")


func armour_after(_armour: int, _value: Variant) -> int:
	return 0

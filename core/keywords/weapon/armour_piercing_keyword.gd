class_name ArmourPiercingKeyword
extends Keyword
## ARMOUR PIERCING (ruling 1 of brief 010): the target's Armour counts as 1
## lower (not below 0) for the injury roll. Several sources stack. Read by
## ArmourModifier, which shows it in the tray ("Armour Piercing: Armour 2 -> 1").


func _init() -> void:
	super(&"armour_piercing", "Armour Piercing", "The target's Armour counts as 1 lower (not below 0).")


func armour_after(armour: int, _value: Variant) -> int:
	return maxi(armour - 1, 0)

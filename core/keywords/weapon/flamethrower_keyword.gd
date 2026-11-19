class_name FlamethrowerKeyword
extends Keyword
## FLAMETHROWER (ruling 11 of brief 010): no attack roll; the attack hits
## automatically and so is never a critical. Sight, range and shooting into
## melee still apply (Attacks).


func _init() -> void:
	super(&"flamethrower", "Flamethrower", "No attack roll: it hits automatically, so it is never a critical.",
		Value.NONE, Holder.ITEM, RANGED_KINDS)


func makes_attack_roll() -> bool:
	return false

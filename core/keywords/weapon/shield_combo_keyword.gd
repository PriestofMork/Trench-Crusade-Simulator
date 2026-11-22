class_name ShieldComboKeyword
extends Keyword
## SHIELD COMBO (ruling 5 of brief 013): beside this two-handed weapon a
## shield takes no hand of the weapon's kind (a melee hand for a melee weapon,
## a ranged hand for a ranged one; Hands). A CUMBERSOME weapon with it may so
## be used with a shield. On a one-handed weapon, or a shield, it does nothing.


func _init() -> void:
	super(&"shield_combo", "Shield Combo", "Beside this two-handed weapon a shield takes no hand of the weapon's kind.")


func shield_hands_freed(weapon: Weapon, model: ModelState) -> Vector2i:
	if weapon.hands < 2 and not Keywords.always_two_handed(weapon, model):
		return Vector2i.ZERO
	match weapon.kind:
		Weapon.Kind.MELEE:
			return Vector2i(1, 0)
		Weapon.Kind.RANGED:
			return Vector2i(0, 1)
	return Vector2i.ZERO

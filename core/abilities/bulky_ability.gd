class_name BulkyAbility
extends Ability
## Bulky (Machine Armour; ruling 7 of brief 013): the model's base is 40 mm
## (unless already larger), its charge bonus is a D3 instead of a D6, and it
## cannot carry a Trench Shield.

const BASE_MM: int = 40
const TRENCH_SHIELD: StringName = &"trench_shield"


func _init() -> void:
	super(&"bulky", "Bulky", "Base 40 mm, charge bonus D3 instead of D6, cannot use a Trench Shield.")


func base_mm(current: int) -> int:
	return maxi(current, BASE_MM)


func charge_bonus_sides() -> int:
	return 3


func loadout_error(item: Weapon, items: Array[Weapon]) -> String:
	for other: Weapon in items:
		if other.id == TRENCH_SHIELD:
			return "%s (%s): no %s." % [item.name, label, other.name]
	return ""

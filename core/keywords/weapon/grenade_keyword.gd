class_name GrenadeKeyword
extends Keyword
## GRENADE (ruling 5 of brief 013): takes no hand, does not count as a weapon
## carried, and may be used any number of times. It is also the item's type
## tag (brief 013b: GRENADE with RANGED(X)); a grenade item does all three.
## With BLAST it must target a model, not the ground (ruling 1 of brief 014).


func _init() -> void:
	super(&"grenade", "Grenade", "Takes no hand, is not counted as a weapon carried, and can be used any number of times.",
		Value.NONE, Holder.ITEM, [Weapon.Kind.GRENADE] as Array[Weapon.Kind])


func blast_needs_model() -> bool:
	return true

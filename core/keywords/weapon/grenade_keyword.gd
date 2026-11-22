class_name GrenadeKeyword
extends Keyword
## GRENADE (ruling 5 of brief 013): takes no hand, does not count as a weapon
## carried, and may be used any number of times. A grenade item (category
## "grenade") already does all three; the keyword is shown and checked to be
## on grenades only.


func _init() -> void:
	super(&"grenade", "Grenade", "Takes no hand, is not counted as a weapon carried, and can be used any number of times.",
		Value.NONE, Holder.ITEM, [Weapon.Kind.GRENADE] as Array[Weapon.Kind])

class_name CumbersomeKeyword
extends Keyword
## CUMBERSOME (ruling 8 of brief 010): always takes two hands, even for a
## STRONG model (Hands). A model with NEGATE CUMBERSOME treats it as if it had
## no CUMBERSOME.


func _init() -> void:
	super(&"cumbersome", "Cumbersome", "Always takes two hands, even for a STRONG model.")


func always_two_handed() -> bool:
	return true


func adjust_hands(need: Vector2i, weapon: Weapon) -> Vector2i:
	match weapon.kind:
		Weapon.Kind.MELEE:
			need.x = maxi(need.x, 2)
		Weapon.Kind.RANGED:
			need.y = maxi(need.y, 2)
	return need

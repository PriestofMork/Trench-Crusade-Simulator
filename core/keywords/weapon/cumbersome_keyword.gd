class_name CumbersomeKeyword
extends Keyword
## CUMBERSOME (ruling 8 of brief 010): always takes two hands, even for a
## STRONG model (Hands). A model with NEGATE CUMBERSOME treats it as if it had
## no CUMBERSOME. With SHIELD COMBO it may be used with a shield (brief 013:
## the shield takes no melee hand beside it; Hands).


func _init() -> void:
	super(&"cumbersome", "Cumbersome", "Always takes two hands, even for a STRONG model. Can be used with a shield if it has Shield Combo.")


func always_two_handed() -> bool:
	return true


func adjust_hands(need: Vector2i, weapon: Weapon) -> Vector2i:
	if weapon.has_kind(Weapon.Kind.MELEE):
		need.x = maxi(need.x, 2)
	if weapon.has_kind(Weapon.Kind.RANGED):
		need.y = maxi(need.y, 2)
	return need

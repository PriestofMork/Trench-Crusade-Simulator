class_name HeldKeyword
extends Keyword
## HELD (ruling 17 of brief 010): the item takes one melee hand and one
## ranged hand at all times (shields, which have no other effect for now).


func _init() -> void:
	super(&"held", "Held", "Takes one melee hand and one ranged hand at all times.")


func adjust_hands(_need: Vector2i, _weapon: Weapon) -> Vector2i:
	return Vector2i(1, 1)

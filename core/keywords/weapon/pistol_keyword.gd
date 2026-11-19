class_name PistolKeyword
extends Keyword
## PISTOL (ruling 13 of brief 010): counts as a melee weapon (a melee hand)
## and a ranged weapon (a ranged hand). A model in melee may Shoot it, but
## only at an enemy it is in melee with, and that shot uses no
## shooting-into-melee d6 (Attacks). As a melee attack it uses the better of
## the Melee and Ranged characteristics (CharacteristicModifier). Shooting it
## and fighting with it in one activation is still blocked unless ASSAULT.


func _init() -> void:
	super(&"pistol", "Pistol", "Also a melee weapon. Can be shot in melee at an enemy it is in melee with. In melee it uses the better of Melee and Ranged.",
		Value.NONE, Holder.ITEM, [Weapon.Kind.RANGED] as Array[Weapon.Kind])


func counts_as_melee() -> bool:
	return true


func shoots_in_melee() -> bool:
	return true


func other_melee_characteristics() -> Array[StringName]:
	return [&"ranged"]


func adjust_hands(need: Vector2i, _weapon: Weapon) -> Vector2i:
	need.x = maxi(need.x, 1)
	return need

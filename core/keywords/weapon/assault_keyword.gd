class_name AssaultKeyword
extends Keyword
## ASSAULT (ruling 3 of brief 010): shooting with this weapon does not stop
## the model charging or fighting that activation, and having charged or
## fought does not stop it shooting with this weapon.


func _init() -> void:
	super(&"assault", "Assault", "Shooting it does not stop charging or fighting this activation, nor the other way round.",
		Value.NONE, Holder.ITEM, RANGED_KINDS)


func lifts_shoot_exclusion() -> bool:
	return true

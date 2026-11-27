class_name ScatterKeyword
extends Keyword
## SCATTER (ruling 8 of brief 014): a missed attack roll with a total below 7
## does not just miss: the opponent moves the point up to (7 - total)" and
## the blast hits there, with no further roll and no critical die (Attacks,
## the SCATTER decision).


func _init() -> void:
	super(&"scatter", "Scatter", "On a miss, the opponent moves the target point up to as many inches as the roll fell short of 7; the blast hits there.",
		Value.NONE, Holder.ITEM, RANGED_KINDS)


func scatters() -> bool:
	return true

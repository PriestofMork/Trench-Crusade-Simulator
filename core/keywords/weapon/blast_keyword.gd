class_name BlastKeyword
extends Keyword
## BLAST (X) (brief 014): the attack is made against a point, a model's base
## centre or (not for a GRENADE) a point on a floor; on a hit, everything
## within X" of the point that the point can see is hit, plus the attacker's
## models within 1" of a hit enemy (Blast.hits()). Only the chosen model
## target gets the critical die. No shooting-into-melee d6. Attacks reads it
## through Keywords.blast_radius().


func _init() -> void:
	super(&"blast", "Blast", "Hits every model within X\" of the target point that the point can see, friends too, plus friends within 1\" of a hit enemy. Only the chosen target gets the critical die.",
		Value.NUMBER, Holder.ITEM, RANGED_KINDS)


func blast_radius(value: Variant) -> float:
	return float(value)

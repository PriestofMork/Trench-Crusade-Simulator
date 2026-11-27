class_name FumbleKeyword
extends Keyword
## FUMBLE (ruling 8a of brief 014): an attack roll totalling 2 lands at the
## attacker's feet: a hit against the attacker itself (with BLAST, a blast at
## the centre of its base), no critical die, no scatter. Only items that list
## it have it ("Keywords are listed, never implied").


func _init() -> void:
	super(&"fumble", "Fumble", "An attack roll of 2 lands at the attacker's feet: it hits the attacker itself (a blast centred on its base).")


func fumbles() -> bool:
	return true

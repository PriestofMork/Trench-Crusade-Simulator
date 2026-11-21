class_name CleaveKeyword
extends Keyword
## CLEAVE (X) (ruling 6 of brief 010): the weapon makes X melee attacks
## instead of one, against the same or different enemies in melee, chosen one
## at a time. All attacks of the main-hand weapon are main-hand, all of an
## off-hand weapon off-hand. It applies to a free attack against a
## retreating model too (Attacks).


func _init() -> void:
	super(&"cleave", "Cleave", "Makes X melee attacks instead of one.", Value.NUMBER, Holder.ITEM,
		[Weapon.Kind.MELEE] as Array[Weapon.Kind])


func attack_count(value: Variant, _attack_kind: StringName) -> int:
	return int(value)

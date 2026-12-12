class_name AmmunitionNotKeyword
extends Keyword
## AMMUNITION NOT(Y) (brief 024): the AMMUNITION of this item may not go on
## a weapon with any of keywords Y (Ammunition).


func _init() -> void:
	super(&"ammunition_not", "Ammunition Not", "Its ammunition may not go on a weapon with these keywords.", Value.KEYWORDS, Holder.ITEM,
		[Weapon.Kind.EQUIPMENT] as Array[Weapon.Kind])

class_name AmmunitionKeyword
extends Keyword
## AMMUNITION(X) (brief 024; Incendiary Ammunition: AMMUNITION(FIRE)): the
## item is assigned, in the warband builder, to one weapon its model carries,
## which gains keywords X (Ammunition). AMMUNITION NOT(Y) on the same item
## names the keywords a weapon must not have to take it (the data's
## "equipment_add_to" check). Only on equipment.


func _init() -> void:
	super(&"ammunition", "Ammunition", "Assigned to one weapon of its model, which gains these keywords.", Value.KEYWORDS, Holder.ITEM,
		[Weapon.Kind.EQUIPMENT] as Array[Weapon.Kind])

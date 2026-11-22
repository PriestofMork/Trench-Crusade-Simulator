class_name LiquidFireAbility
extends CriticalIgnoresArmourAbility
## Liquid Fire (Incendiary Grenades): see CriticalIgnoresArmourAbility.


func _init() -> void:
	super(&"liquid_fire", "Liquid Fire", "On a critical with this weapon, the injury roll has IGNORE ARMOUR.")

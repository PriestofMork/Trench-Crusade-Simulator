class_name BullsEyeAbility
extends CriticalIgnoresArmourAbility
## Bull's Eye (Sniper Rifle): see CriticalIgnoresArmourAbility.


func _init() -> void:
	super(&"bulls_eye", "Bull's Eye", "On a critical with this weapon, the injury roll has IGNORE ARMOUR.")

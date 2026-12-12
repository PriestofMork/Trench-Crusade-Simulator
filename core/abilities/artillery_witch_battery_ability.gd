class_name ArtilleryWitchBatteryAbility
extends Ability
## Artillery Witch Battery (warband building): up to 2 Artillery Witches
## when everything else in the warband (the Witches left out) costs 1,000
## ducats or more; otherwise the roster's own maximum (1).

const RAISED: int = 2
const RAISED_AT: int = 1000


func _init() -> void:
	super(&"artillery_witch_battery", "Artillery Witch Battery", "Up to 2 Artillery Witches if everything else in the warband costs 1,000 ducats or more.")


func roster_max(base_max: int, others_ducats: int) -> int:
	return RAISED if others_ducats >= RAISED_AT else base_max

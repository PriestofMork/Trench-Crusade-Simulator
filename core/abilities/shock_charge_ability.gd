class_name ShockChargeAbility
extends Ability
## Shock Charge (Shock Trooper; ruling 7 of brief 013): its charge bonus rolls
## two dice and keeps the highest: +1 die on the charge bonus roll.


func _init() -> void:
	super(&"shock_charge", "Shock Charge", "Its charge bonus rolls 2 dice and keeps the highest.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.context.get(ChargeExecution.CHARGE_BONUS, false):
		return [RollModifier.new(label, 1, false, id)]
	return []

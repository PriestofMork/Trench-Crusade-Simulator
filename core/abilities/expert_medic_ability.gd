class_name ExpertMedicAbility
extends Ability
## Expert Medic (Combat Medic; ruling 7 of brief 013): +2 dice on its Treat
## roll.

const DICE: int = 2


func _init() -> void:
	super(&"expert_medic", "Expert Medic", "+2 dice on its Treat roll.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind == RollRequest.Kind.SUCCESS and request.action_id == TreatAbility.ACTION and not request.context.has(Attacks.ATTACK_KIND):
		return [RollModifier.new(label, DICE, false, id)]
	return []

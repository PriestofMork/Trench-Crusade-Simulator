class_name EvilPowerAbility
extends Ability
## Evil Power (Blasphemous Staff): +1 die on the carrier's success and risky
## rolls, except attack rolls and the Dash's own roll.

const DASH: StringName = &"dash"


func _init() -> void:
	super(&"evil_power", "Evil Power", "+1 die on its success and risky rolls, except attack rolls and the Dash roll.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS or request.context.has(Attacks.ATTACK_KIND):
		return []
	if request.action_id == DASH and request.context.is_empty():
		return []
	return [RollModifier.new(label, 1, false, id)]

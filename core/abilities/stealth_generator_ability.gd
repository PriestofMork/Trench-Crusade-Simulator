class_name StealthGeneratorAbility
extends Ability
## Stealth Generator (Death Commando): ranged attack rolls against the model
## get -1 die.


## Asks the ability of the attack's target (not its actor).
class TargetModifiers:
	extends RollModifierProvider
	var ability: StealthGeneratorAbility

	func _init(p_ability: StealthGeneratorAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.SUCCESS or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.RANGED:
			return []
		var target: ModelState = state.get_model(request.target_id)
		if target == null or not target.has_ability(ability.id):
			return []
		return [RollModifier.new(ability.label, -1, false, id)]


func _init() -> void:
	super(&"stealth_generator", "Stealth Generator", "Ranged attacks against it get -1 die.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(TargetModifiers.new(self))

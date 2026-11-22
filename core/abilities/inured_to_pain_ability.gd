class_name InuredToPainAbility
extends Ability
## Inured to Pain (Martyrdom Pills; ruling 7 of brief 013): from deployment
## on, the model has NEGATE FEAR (the item's model keyword) and the injury
## rolls of attacks that hit it get -1 die. A provider of its own: it reads
## the target, not the roller.


class Provider:
	extends RollModifierProvider
	var ability: InuredToPainAbility

	func _init(p_ability: InuredToPainAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.INJURY or not request.context.has(Attacks.ATTACK_KIND):
			return []
		var target: ModelState = state.get_model(request.target_id)
		if target == null or not target.has_ability(ability.id):
			return []
		return [RollModifier.new(ability.label, -1, false, id)]


func _init() -> void:
	super(&"inured_to_pain", "Inured to Pain", "Has NEGATE FEAR; attacks that hit it get -1 injury die.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(Provider.new(self))

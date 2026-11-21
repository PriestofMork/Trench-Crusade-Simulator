class_name AbilityModifiers
extends RollModifierProvider
## The roll modifier provider of one ability (Ability.add_modifiers()): on
## the rolls made by a model with the ability, it asks Ability.roll_modifiers().

var ability: Ability


func _init(p_ability: Ability) -> void:
	ability = p_ability
	id = p_ability.id


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	var model: ModelState = state.get_model(request.actor_id)
	if model == null or not model.has_ability(ability.id):
		return []
	return ability.roll_modifiers(state, request, model)

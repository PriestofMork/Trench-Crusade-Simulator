class_name FearKeyword
extends Keyword
## FEAR (ruling 4 of brief 010b; a model keyword): melee attack rolls against
## the model get -1 die ("Fear" in the roll breakdown), unless the attacker
## has FEAR itself or NEGATE FEAR. A modifier provider of its own (Provider),
## registered by install(): it reads the target's keywords, not the weapon's.

const DICE: int = -1


## The provider: on melee attack rolls (success rolls whose context says a
## melee attack) against a model with FEAR.
class Provider:
	extends RollModifierProvider
	var keyword: FearKeyword

	func _init(p_keyword: FearKeyword) -> void:
		keyword = p_keyword
		id = p_keyword.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.SUCCESS or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.MELEE:
			return []
		var target: ModelState = state.get_model(request.target_id)
		if Keywords.model_entry(target, id) == null:
			return []
		var attacker: ModelState = state.get_model(request.actor_id)
		if attacker != null and (Keywords.model_entry(attacker, id) != null or Abilities.negates(state, attacker, id)):
			return []
		return [RollModifier.new(keyword.label, DICE, false, id)]


func _init() -> void:
	super(&"fear", "Fear", "Melee attacks against it get -1 die, unless the attacker has FEAR or NEGATE FEAR.", Value.NONE, Holder.MODEL)


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(Provider.new(self))

class_name LawOfHellAbility
extends Ability
## Law of Hell (Wretched): if a Wretched's attack takes an enemy ELITE model
## Out of Action, the Wretched is removed from the game at once
## (TurnFlow.remove_from_game(): not Out of Action; it no longer counts for
## morale). Read on the attack's own injury roll.

const ELITE: String = "ELITE"


class Reaction:
	extends RollReaction
	var ability: LawOfHellAbility

	func _init(p_ability: LawOfHellAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func react(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
		var request: RollRequest = result.request
		if request.kind != RollRequest.Kind.INJURY or not request.context.has(Attacks.ATTACK_KIND):
			return
		var wretched: ModelState = state.get_model(request.actor_id)
		var target: ModelState = state.get_model(request.target_id)
		if wretched == null or target == null or not wretched.has_ability(ability.id) or wretched.removed:
			return
		if target.player == wretched.player or not target.out_of_action:
			return
		if target.unit == null or not target.unit.tags().has(ELITE):
			return
		TurnFlow.remove_from_game(state, wretched, events, "%s: it took an enemy ELITE model Out of Action" % ability.label)


func _init() -> void:
	super(&"law_of_hell", "Law of Hell", "If its attack takes an enemy ELITE model Out of Action, it is removed from the game at once.")


func install(rules: Ruleset) -> void:
	rules.add_reaction(Reaction.new(self))

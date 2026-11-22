class_name AbsoluteFaithAbility
extends Ability
## Absolute Faith (Sniper Priest; ruling 7 of brief 013): the opponent cannot
## spend blood markers for -dice on the model's ranged attack rolls.

## The marker spending it forbids (core_rules.json, "marker_spending").
const BLOOD: StringName = &"blood"


func _init() -> void:
	super(&"absolute_faith", "Absolute Faith", "The opponent cannot spend blood markers to give its ranged attacks -dice.")


func refuses_spending(_state: GameState, request: RollRequest, model: ModelState, provider_id: StringName, by_opponent: bool) -> bool:
	return (
		by_opponent and provider_id == BLOOD and request.kind == RollRequest.Kind.SUCCESS
		and request.actor_id == model.id and request.context.get(Attacks.ATTACK_KIND, &"") == Attacks.RANGED
	)

class_name CoverModifier
extends AttackModifier
## docs/rules/attacks.md, "Cover" (ruling 6 of brief 009): the target is in
## cover from the attacker (Cover.in_cover()), or always is by a model
## keyword of its (COVER, brief 013; Keywords.always_in_cover()).


func applies_to(state: GameState, _request: RollRequest, attacker: ModelState, target: ModelState) -> bool:
	return Keywords.always_in_cover(target) or Cover.in_cover(state, attacker, target)

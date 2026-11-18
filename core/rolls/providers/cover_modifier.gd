class_name CoverModifier
extends AttackModifier
## docs/rules/attacks.md, "Cover" (ruling 6 of brief 009): the target is in
## cover from the attacker (Cover.in_cover()).


func applies_to(state: GameState, _request: RollRequest, attacker: ModelState, target: ModelState) -> bool:
	return Cover.in_cover(state, attacker, target)

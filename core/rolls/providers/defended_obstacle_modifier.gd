class_name DefendedObstacleModifier
extends AttackModifier
## docs/rules/attacks.md, "Defended obstacle" (ruling 9 of brief 009): the
## target is within 1" of a piece that can cover its base and lies at least
## partly between the two models (Cover.behind_obstacle()).


func applies_to(state: GameState, _request: RollRequest, attacker: ModelState, target: ModelState) -> bool:
	return Cover.behind_obstacle(state, attacker, target)

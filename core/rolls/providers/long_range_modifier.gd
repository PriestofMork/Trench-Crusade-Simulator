class_name LongRangeModifier
extends AttackModifier
## docs/rules/attacks.md, "Ranged attack": the target is more than half the
## weapon's range away (edge to edge in 3D; exactly half is not long range).


func applies_to(state: GameState, request: RollRequest, attacker: ModelState, target: ModelState) -> bool:
	var weapon: Weapon = state.rules.items.get_item(request.weapon_id)
	return weapon != null and weapon.is_ranged() and Attacks.is_long_range(weapon, attacker, target)


func applies_to_point(state: GameState, request: RollRequest, attacker: ModelState, point: Vector3) -> bool:
	var weapon: Weapon = state.rules.items.get_item(request.weapon_id)
	return weapon != null and weapon.is_ranged() and Attacks.point_is_long_range(weapon, attacker, point)

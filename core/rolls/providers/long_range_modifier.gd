class_name LongRangeModifier
extends AttackModifier
## docs/rules/attacks.md, "Ranged attack": the target is more than half the
## weapon's range away (edge to edge in 3D; exactly half is not long range).


func applies_to(state: GameState, request: RollRequest, attacker: ModelState, target: ModelState) -> bool:
	var weapon: Weapon = state.rules.weapons.get_weapon(request.weapon_id)
	return weapon != null and weapon.is_ranged() and Attacks.is_long_range(weapon, attacker, target)

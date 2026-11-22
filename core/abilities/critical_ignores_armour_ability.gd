class_name CriticalIgnoresArmourAbility
extends Ability
## Bull's Eye (Sniper Rifle) and Liquid Fire (Incendiary Grenades; ruling 7
## of brief 013): on a critical with the item, its injury roll has IGNORE
## ARMOUR (the target's Armour counts as 0; ArmourModifier).


func armour_after(state: GameState, request: RollRequest, _model: ModelState, armour: int) -> int:
	if request.kind == RollRequest.Kind.INJURY and request.context.get(Attacks.CRITICAL, false) and item_has_it(state, request):
		return 0
	return armour

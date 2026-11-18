class_name WeaponDiceModifier
extends RollModifierProvider
## The weapon's own dice (ruling 2 of brief 009): its attack modifier on the
## success roll of an attack made with it, its injury modifier on the injury
## roll of a hit with it. The weapon is the request's weapon_id; only rolls
## of attacks (the context has an attack kind) count.


func _init(p_id: StringName) -> void:
	id = p_id


func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
	if not request.context.has(Attacks.ATTACK_KIND):
		return []
	var weapon: Weapon = state.rules.weapons.get_weapon(request.weapon_id)
	if weapon == null:
		return []
	var dice: int = 0
	match request.kind:
		RollRequest.Kind.SUCCESS:
			dice = weapon.attack_dice
		RollRequest.Kind.INJURY:
			dice = weapon.injury_dice
	if dice == 0:
		return []
	return [RollModifier.new("%s %+d" % [weapon.name, dice], dice, false, id)]

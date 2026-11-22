class_name AlloyShotAbility
extends Ability
## Tungsten-Orichalcum Alloy Shot (Heavy Shotgun; ruling 7 of brief 013): +1
## injury die on hits with the item at short range (not long range: within
## half its range).


func _init() -> void:
	super(&"alloy_shot", "Tungsten-Orichalcum Alloy Shot", "+1 injury die with this weapon at short range.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(state: GameState, request: RollRequest, model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.RANGED:
		return []
	if not item_has_it(state, request):
		return []
	var weapon: Weapon = state.rules.items.get_item(request.weapon_id)
	var target: ModelState = state.get_model(request.target_id)
	if target == null or Attacks.is_long_range(weapon, model, target):
		return []
	return [RollModifier.new("%s: short range" % label, 1, false, id)]

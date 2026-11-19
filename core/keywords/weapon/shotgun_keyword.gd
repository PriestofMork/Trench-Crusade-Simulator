class_name ShotgunKeyword
extends Keyword
## SHOTGUN (ruling 16 of brief 010): at long range the -1 die moves from the
## attack roll to the injury roll: it takes the place of the long range
## provider on the attack roll, and adds -1 die to the injury roll at long
## range ("Shotgun: long range on injury").

## The provider it replaces on the attack roll (core_rules.json).
const LONG_RANGE: StringName = &"long_range"


func _init() -> void:
	super(&"shotgun", "Shotgun", "At long range, -1 die on the injury roll instead of on the attack roll.",
		Value.NONE, Holder.ITEM, RANGED_KINDS)


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func suppresses(provider_id: StringName, request: RollRequest) -> bool:
	return provider_id == LONG_RANGE and request.kind == RollRequest.Kind.SUCCESS


func roll_modifiers(state: GameState, request: RollRequest, _value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.RANGED:
		return []
	var weapon: Weapon = state.rules.weapons.get_weapon(request.weapon_id)
	var attacker: ModelState = state.get_model(request.actor_id)
	var target: ModelState = state.get_model(request.target_id)
	if weapon == null or attacker == null or target == null or not Attacks.is_long_range(weapon, attacker, target):
		return []
	return [RollModifier.new("%s: long range on injury" % label, -1, false, id)]

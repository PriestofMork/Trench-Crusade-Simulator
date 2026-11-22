class_name DiceKeyword
extends Keyword
## +X / -X DICE (ruling 5 of brief 013): X dice more (or fewer) on the attack
## roll of an attack with the weapon. Data: {"dice": 1} or {"dice": -1}.

const WEAPON_KINDS: Array[Weapon.Kind] = [Weapon.Kind.RANGED, Weapon.Kind.MELEE, Weapon.Kind.GRENADE]


func _init() -> void:
	super(&"dice", "Dice", "Plus or minus dice on the attack roll with this weapon.", Value.SIGNED, Holder.ITEM, WEAPON_KINDS)


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS:
		return []
	return [RollModifier.new(text(value), int(value), false, id)]

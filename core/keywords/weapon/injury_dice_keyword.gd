class_name InjuryDiceKeyword
extends Keyword
## +X / -X INJURY DICE (ruling 5 of brief 013): X dice more (or fewer) on the
## injury roll of a hit with the weapon. Data: {"injury_dice": 1}.


func _init() -> void:
	super(&"injury_dice", "Injury Dice", "Plus or minus dice on the injury roll of a hit with this weapon.",
		Value.SIGNED, Holder.ITEM, DiceKeyword.WEAPON_KINDS)


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY:
		return []
	return [RollModifier.new(text(value), int(value), false, id)]

class_name InjuryModifierKeyword
extends Keyword
## +X INJURY MODIFIER (ruling 5 of brief 013): a flat X added to the total of
## the injury roll of a hit with the weapon (after the dice, like Armour).
## Data: {"injury_modifier": 1}.


func _init() -> void:
	super(&"injury_modifier", "Injury Modifier", "A flat number added to the injury roll total of a hit with this weapon.",
		Value.SIGNED, Holder.ITEM, DiceKeyword.WEAPON_KINDS)


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, value: Variant) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY:
		return []
	return [RollModifier.to_total(text(value), int(value), id)]

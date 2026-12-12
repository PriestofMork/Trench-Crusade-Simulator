class_name InfernalStrikeAbility
extends Ability
## Infernal Strike (Infernal Bomb): if the attack on an enemy model succeeds,
## or it fails and scatters onto a model's base, that model's injury roll
## has DEADLY (one more base die). Other models in the blast roll normally.


func _init() -> void:
	super(&"infernal_strike", "Infernal Strike", "The model the bomb hits (its target on a success, or the one it scatters onto) gets DEADLY on its injury roll.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.INJURY or not request.context.get(Attacks.PRIMARY, false) or not item_has_it(state, request):
		return []
	return [RollModifier.kept_dice("%s: DEADLY" % label, 1, id)]

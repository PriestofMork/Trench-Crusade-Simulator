class_name DespatchAbility
extends Ability
## Despatch (Misericordia; brief 023): attacks with the item have IGNORE
## ARMOUR against a Down target (ArmourModifier asks armour_after()).


func _init() -> void:
	super(&"despatch", "Despatch", "IGNORE ARMOUR against a Down target.")


func armour_after(state: GameState, request: RollRequest, _model: ModelState, armour: int) -> int:
	if request.kind != RollRequest.Kind.INJURY or not item_has_it(state, request):
		return armour
	var target: ModelState = state.get_model(request.target_id)
	return 0 if target != null and target.down else armour

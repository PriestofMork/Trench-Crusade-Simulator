class_name SilentAbility
extends Ability
## Silent (Silenced Pistol): +1 die on its attack roll if the attacker is in
## contact with a terrain piece at least 1/2" tall lying between it and the
## target (the line between the base centres crosses the piece's footprint).


func _init() -> void:
	super(&"silent", "Silent", "+1 die on its attack if the attacker is in contact with terrain at least 1/2\" tall between it and the target.")


func install(rules: Ruleset) -> void:
	add_modifiers(rules)


func roll_modifiers(state: GameState, request: RollRequest, model: ModelState) -> Array[RollModifier]:
	if request.kind != RollRequest.Kind.SUCCESS or not request.context.has(Attacks.ATTACK_KIND) or not item_has_it(state, request):
		return []
	var target: ModelState = state.get_model(request.target_id)
	if target == null or not TerrainContact.touches_between(state, model, target.position):
		return []
	return [RollModifier.new(label, 1, false, id)]

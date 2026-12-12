class_name DuckAbility
extends Ability
## Duck (Infernal Bomb): a model hit by its blast that is in contact with a
## terrain piece at least 1/2" tall lying between it and the target point
## (the line from the point to its base centre crosses the piece's
## footprint; TerrainContact) gets -1 injury die.


class TargetModifiers:
	extends RollModifierProvider
	var ability: DuckAbility

	func _init(p_ability: DuckAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.INJURY or not request.context.has(Attacks.BLAST_POINT):
			return []
		if not ability.item_has_it(state, request):
			return []
		var target: ModelState = state.get_model(request.target_id)
		if target == null or not TerrainContact.touches_between(state, target, request.context[Attacks.BLAST_POINT]):
			return []
		return [RollModifier.new(ability.label, -1, false, id)]


func _init() -> void:
	super(&"duck", "Duck", "A model in contact with terrain at least 1/2\" tall between it and the blast's point gets -1 injury die.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(TargetModifiers.new(self))

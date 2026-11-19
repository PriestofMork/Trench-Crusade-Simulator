class_name BlockKeyword
extends Keyword
## BLOCK (ruling 5 of brief 010): a model attacking the owner of this item in
## melee gets -1 die if it charged the owner this activation (the charged
## models recorded on the activation since brief 007). Once, however many
## BLOCK items the owner has. Its own provider, since it is read from the
## target's items, not the attacker's weapon.


## The provider: on melee attack rolls against an owner of a BLOCK item.
class Provider:
	extends RollModifierProvider
	var keyword: Keyword

	func _init(p_keyword: Keyword) -> void:
		keyword = p_keyword
		id = p_keyword.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.SUCCESS or request.context.get(Attacks.ATTACK_KIND, &"") != Attacks.MELEE:
			return []
		if state.turn.active_model_id != request.actor_id or not state.turn.charged.has(request.target_id):
			return []
		var target: ModelState = state.get_model(request.target_id)
		var attacker: ModelState = state.get_model(request.actor_id)
		if target == null or attacker == null:
			return []
		for item: Weapon in Keywords.items_of(state.rules.weapons, target):
			if Keywords.entry_of(item, keyword.id, [attacker, target]) != null:
				return [RollModifier.new("%s: charged model %d (%s)" % [keyword.label, target.id, item.name], -1, false, keyword.id)]
		return []


func _init() -> void:
	super(&"block", "Block", "A model that charged its owner this activation gets -1 die on melee attacks against it.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(Provider.new(self))

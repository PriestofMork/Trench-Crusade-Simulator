class_name AbioticLifeAbility
extends Ability
## Abiotic Life (Artillery Witch): injury rolls against it from GAS attacks
## get -1 injury die.

const GAS: StringName = &"gas"


class TargetModifiers:
	extends RollModifierProvider
	var ability: AbioticLifeAbility

	func _init(p_ability: AbioticLifeAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.INJURY:
			return []
		var target: ModelState = state.get_model(request.target_id)
		var item: Weapon = state.rules.items.get_item(request.weapon_id)
		if target == null or not target.has_ability(ability.id) or item == null or not item.has_keyword(GAS):
			return []
		return [RollModifier.new(ability.label, -1, false, id)]


func _init() -> void:
	super(&"abiotic_life", "Abiotic Life", "Injury rolls against it from GAS attacks get -1 injury die.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(TargetModifiers.new(self))

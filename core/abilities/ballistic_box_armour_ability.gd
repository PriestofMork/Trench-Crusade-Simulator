class_name BallisticBoxArmourAbility
extends Ability
## Ballistic Box Armour (Engineer Body Armour; brief 023): injury rolls
## against the wearer from a SHRAPNEL attack (a weapon listing SHRAPNEL, or a
## mine: Mines.SHRAPNEL in the context) get -1 die, IGNORE ARMOUR or not.

const SHRAPNEL: StringName = &"shrapnel"


## Asks the ability of the injury roll's target (not its actor).
class TargetModifiers:
	extends RollModifierProvider
	var ability: BallisticBoxArmourAbility

	func _init(p_ability: BallisticBoxArmourAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.INJURY:
			return []
		var target: ModelState = state.get_model(request.target_id)
		if target == null or not target.has_ability(ability.id) or not ability.shrapnel(state, request):
			return []
		return [RollModifier.new(ability.label, -1, false, id)]


func _init() -> void:
	super(&"ballistic_box_armour", "Ballistic Box Armour", "-1 injury die against SHRAPNEL attacks, even with IGNORE ARMOUR.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(TargetModifiers.new(self))


## Whether `request` is an injury roll from a SHRAPNEL source.
func shrapnel(state: GameState, request: RollRequest) -> bool:
	if request.context.get(SHRAPNEL, false):
		return true
	var item: Weapon = state.rules.items.get_item(request.weapon_id)
	if item == null:
		return false
	for entry: KeywordEntry in item.keywords:
		if entry.id() == SHRAPNEL:
			return true
	return false

class_name FanfareAbility
extends Ability
## Fanfare (the Musical Instrument; ruling 7 of brief 013): friendly models
## within 4" of the model (itself included) get +1 die on their Dash roll. A
## provider of its own: the roller need not have the ability.

const RANGE: float = 4.0
const DASH: StringName = &"dash"


class Provider:
	extends RollModifierProvider
	var ability: FanfareAbility

	func _init(p_ability: FanfareAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		# The Dash's own roll has no context (its climbs and jumps have MOVE_ROLL).
		if request.kind != RollRequest.Kind.SUCCESS or request.action_id != DASH or not request.context.is_empty():
			return []
		var roller: ModelState = state.get_model(request.actor_id)
		if roller == null:
			return []
		for holder: ModelState in state.models:
			if holder.player != roller.player or not holder.on_table() or not holder.has_ability(ability.id):
				continue
			if holder.id == roller.id or MeleeZone.gap(holder, roller) <= RANGE + MeleeZone.EPSILON:
				return [RollModifier.new(ability.label, 1, false, id)]
		return []


func _init() -> void:
	super(&"fanfare", "Fanfare", "Friendly models within 4\" get +1 die on their Dash roll.")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(Provider.new(self))

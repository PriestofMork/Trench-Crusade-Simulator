class_name UnholyHymnsAbility
extends Ability
## Unholy Hymns (Heretic Chorister): enemy models within 8" of at least one
## model with it get -1 die on their success rolls. Several do not stack.

const RANGE: float = 8.0


## Asks for any roll: is its actor an enemy near a Chorister?
class Aura:
	extends RollModifierProvider
	var ability: UnholyHymnsAbility

	func _init(p_ability: UnholyHymnsAbility) -> void:
		ability = p_ability
		id = p_ability.id

	func modifiers(state: GameState, request: RollRequest) -> Array[RollModifier]:
		if request.kind != RollRequest.Kind.SUCCESS:
			return []
		var actor: ModelState = state.get_model(request.actor_id)
		if actor == null or not actor.on_table():
			return []
		for holder: ModelState in state.models_on_table():
			if holder.player != actor.player and holder.has_ability(ability.id) and Within.inches(MeleeZone.gap(holder, actor), RANGE):
				return [RollModifier.new(ability.label, -1, false, id)]
		return []


func _init() -> void:
	super(&"unholy_hymns", "Unholy Hymns", "Enemy models within 8\" get -1 die on success rolls (several Choristers do not stack).")


func install(rules: Ruleset) -> void:
	rules.add_modifier_provider(Aura.new(self))

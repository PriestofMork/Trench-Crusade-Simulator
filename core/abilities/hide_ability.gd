class_name HideAbility
extends Ability
## Hide (Death Commando; docs/rules/heretic-legion.md): an action only in
## contact with a terrain piece at least 1/2" high (TerrainContact). A risky
## success roll at +1 die; on a success the model is hidden (Hiding: no
## enemy may pick it as the target of a ranged attack or a charge, until it
## moves, attacks at range or an enemy comes within 1.5"). A failure ends
## the activation.

const ACTION: StringName = &"hide"
const DICE: int = 1


class Behaviour:
	extends ActionBehaviour

	func unavailable_reason(state: GameState, model: ModelState, _action: ActionDef) -> String:
		if model.hidden:
			return "Model %d is hidden already." % model.id
		if not TerrainContact.touches_any(state, model):
			return "Hide: only in contact with a terrain piece at least 1/2\" high."
		return ""

	func begin(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent], _plan: ActionPlan = null) -> void:
		var request: RollRequest = RollRequest.success(model.player, model.id, action.id, action.risky, action.label)
		request.on_resolved = HideAbility.on_resolved
		RollPipeline.start(state, request, events)


func _init() -> void:
	super(&"hide", "Hide", "Risky action at +1 die, only in contact with terrain at least 1/2\" high. On a success it is hidden: no enemy may target it with a ranged attack or a charge until it moves, attacks at range or an enemy comes within 1.5\".")


func install(rules: Ruleset) -> void:
	var action: ActionDef = ActionDef.new(ACTION, label, false, true, Behaviour.new(), ActionDef.Melee.ANY)
	action.ability = id
	rules.add_action(action)
	add_modifiers(rules)


func roll_modifiers(_state: GameState, request: RollRequest, _model: ModelState) -> Array[RollModifier]:
	if request.kind == RollRequest.Kind.SUCCESS and request.action_id == ACTION and request.context.is_empty():
		return [RollModifier.new(label, DICE, false, id)]
	return []


static func on_resolved(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var model: ModelState = state.get_model(result.request.actor_id)
	if result.is_success() and model != null and model.on_table():
		Hiding.hide(model, events)

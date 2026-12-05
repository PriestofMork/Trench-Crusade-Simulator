class_name HoldYourFireAbility
extends Ability
## Hold Your Fire! (Lieutenant; brief 023, ruling 4): an action against an
## enemy model in the Lieutenant's line of sight that the opponent could
## activate now (on the table, not activated this turn). The Lieutenant's
## activation ends, and the opponent's next activation must be that model
## (TurnState.forced_model_id; TurnFlow.activation_error() refuses any other).
## A Fireteam partner of it joins as usual.

const ACTION: StringName = &"hold_your_fire"


class Behaviour:
	extends ActionBehaviour

	func needs_target() -> bool:
		return true

	func plan_for(
		state: GameState, model: ModelState, _action: ActionDef, target_id: int, _allow_rolls: bool = false,
		_descent_mode: Transitions.DescentMode = Transitions.DescentMode.DROP, _weapon_slot: int = -1
	) -> ActionPlan:
		var plan: ActionPlan = ActionPlan.new()
		plan.target_id = target_id
		plan.error = HoldYourFireAbility.target_error(state, model, state.get_model(target_id), target_id)
		return plan

	func unavailable_reason(state: GameState, model: ModelState, _action: ActionDef) -> String:
		for other: ModelState in state.models:
			if HoldYourFireAbility.target_error(state, model, other, other.id) == "":
				return ""
		return "Hold Your Fire!: no enemy in sight that could activate now."

	func begin(state: GameState, model: ModelState, _action: ActionDef, events: Array[GameEvent], plan: ActionPlan = null) -> void:
		state.turn.forced_model_id = plan.target_id
		events.append(GameEvent.new(GameEvent.Kind.ACTIVATION_FORCED, 1 - model.player, plan.target_id, {
			"by_id": model.id, "target_id": plan.target_id,
		}))
		TurnFlow.end_activation(state, events, "Hold Your Fire!")


func _init() -> void:
	super(&"hold_your_fire", "Hold Your Fire!", "Action: pick an enemy in sight that has not activated; this activation ends and the opponent must activate that model next.")


func install(rules: Ruleset) -> void:
	var action: ActionDef = ActionDef.new(ACTION, label, false, false, Behaviour.new(), ActionDef.Melee.ANY)
	action.ability = id
	rules.add_action(action)


## Why `model` may not pick `target` for Hold Your Fire!, or "".
static func target_error(state: GameState, model: ModelState, target: ModelState, target_id: int) -> String:
	if target == null:
		return "No model with id %d." % target_id
	if target.player == model.player:
		return "Model %d is not an enemy." % target.id
	if not target.is_fighter():
		return "Model %d cannot be activated." % target.id
	if state.turn.has_activated(target.id):
		return "Model %d has already activated this turn." % target.id
	if not state.rules.sight.can_see(state, model, target):
		return "Model %d cannot see model %d." % [model.id, target.id]
	return ""

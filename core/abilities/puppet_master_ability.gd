class_name PuppetMasterAbility
extends Ability
## Puppet Master (Heretic Priest; docs/rules/heretic-legion.md): an action
## against one other model, friend or foe, within 12" and in sight, picked
## when it is declared. A risky success roll (a failure ends the activation).
## On a success a D6: the Priest's player then moves that model up to that
## many inches in one straight line (LINE_MOVE, LineMoveCommand; LineMove).
## Leaving melee that way is a retreat (free attacks first: PuppetMove);
## it is never a charge, and the moved model's own activation is not used.

const ACTION: StringName = &"puppet_master"
const RANGE: float = 12.0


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
		plan.error = PuppetMasterAbility.target_error(state, model, state.get_model(target_id), target_id)
		return plan

	func begin(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent], plan: ActionPlan = null) -> void:
		var request: RollRequest = RollRequest.success(model.player, model.id, action.id, action.risky, action.label)
		request.target_id = plan.target_id if plan != null else -1
		request.on_resolved = PuppetMasterAbility.on_resolved
		RollPipeline.start(state, request, events)


func _init() -> void:
	super(&"puppet_master", "Puppet Master", "Risky action: pick another model, friend or foe, within 12\" and in sight. On a success, the Priest's player moves it up to D6\" in one straight line.")


func install(rules: Ruleset) -> void:
	var action: ActionDef = ActionDef.new(ACTION, label, false, true, Behaviour.new(), ActionDef.Melee.ANY)
	action.ability = id
	rules.add_action(action)


## Why `priest` may not pick `target` for Puppet Master, or "".
static func target_error(state: GameState, priest: ModelState, target: ModelState, target_id: int) -> String:
	if target == null:
		return "No model with id %d." % target_id
	if target.id == priest.id:
		return "Puppet Master moves another model, not the Priest."
	if not target.on_table() or not target.is_fighter():
		return "Model %d is not a model on the table." % target.id
	if not Within.inches(MeleeZone.gap(priest, target), RANGE):
		return "Model %d is more than 12\" away (%.1f\")." % [target.id, MeleeZone.gap(priest, target)]
	if not state.rules.sight.can_see(state, priest, target):
		return "Model %d cannot see model %d." % [priest.id, target.id]
	return ""


## After the risky roll: on a success, the D6.
static func on_resolved(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	if not result.is_success():
		return
	var priest: ModelState = state.get_model(result.request.actor_id)
	var target: ModelState = state.get_model(result.request.target_id)
	if priest == null or target == null or not priest.on_table() or not target.on_table():
		return
	var request: RollRequest = RollRequest.d6(priest.player, priest.id, target.id, ACTION, "Puppet Master: how far")
	request.on_resolved = PuppetMasterAbility.on_distance
	RollPipeline.start(state, request, events)


## The D6 is the most the model may be moved: its player chooses the line.
static func on_distance(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var priest: ModelState = state.get_model(result.request.actor_id)
	var target: ModelState = state.get_model(result.request.target_id)
	if priest == null or target == null or not target.on_table():
		return
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.LINE_MOVE, priest.player,
		"Puppet Master: move model %d up to %d\" in one straight line, or not at all." % [target.id, result.total]
	)
	decision.model_id = target.id
	decision.by_id = priest.id
	decision.budget = float(result.total)
	decision.action_id = ACTION
	events.append(GameEvent.new(GameEvent.Kind.LINE_MOVE_OFFERED, priest.player, target.id, {
		"by_id": priest.id, "inches": result.total,
	}))
	TurnFlow.ask(state, decision, events)

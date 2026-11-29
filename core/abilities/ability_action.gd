class_name AbilityAction
extends Ability
## An ability that is an action with a success roll and, on a success, an
## effect on one model the player picks (brief 013: Treat, God is With Us!).
## Subclasses give the action's id, whether it is risky, the options
## (options_for(): model id and the subclass's own code each, with a label)
## and the effect (apply_option()). With one option it is taken at once;
## with several the player picks (OPTION_CHOICE); with none the action is
## unavailable. The roll is risky by ActionDef.risky, so a failure ends the
## activation (RiskyFailureReaction).

## The action's id and whether its roll is risky.
var action_id: StringName
var risky: bool = true


## The action: the roll, then the choice.
class Behaviour:
	extends ActionBehaviour
	var ability: AbilityAction

	func _init(p_ability: AbilityAction) -> void:
		ability = p_ability

	func unavailable_reason(state: GameState, model: ModelState, _action: ActionDef) -> String:
		if ability.options_for(state, model).is_empty():
			return ability.nothing_text()
		return ""

	func begin(state: GameState, model: ModelState, action: ActionDef, events: Array[GameEvent], _plan: ActionPlan = null) -> void:
		var request: RollRequest = RollRequest.success(model.player, model.id, action.id, action.risky, action.label)
		request.on_resolved = AbilityAction.on_resolved
		RollPipeline.start(state, request, events)


func _init(p_id: StringName, p_label: String, p_meaning: String, p_action_id: StringName, p_risky: bool = true) -> void:
	super(p_id, p_label, p_meaning)
	action_id = p_action_id
	risky = p_risky


func install(rules: Ruleset) -> void:
	var action: ActionDef = ActionDef.new(action_id, label, false, risky, Behaviour.new(self), ActionDef.Melee.ANY)
	action.ability = id
	rules.add_action(action)


## [model id, code] pairs `model` may pick now, with their labels: {"options":
## Array[Vector2i], "labels": PackedStringArray}. Override options_for().
func options_for(_state: GameState, _model: ModelState) -> Array[Vector2i]:
	return []


func option_label(_state: GameState, _option: Vector2i) -> String:
	return ""


## What the action's button says when there is nothing to pick.
func nothing_text() -> String:
	return "%s: no model to pick." % label


## Applies the effect of `option`.
func apply_option(_state: GameState, _model: ModelState, _option: Vector2i, _events: Array[GameEvent]) -> void:
	pass


## The ability whose action `action_id` is.
static func of_action(state: GameState, p_action_id: StringName) -> AbilityAction:
	var action: ActionDef = state.rules.action(p_action_id)
	if action == null:
		return null
	return AbilityRegistry.standard().get_ability(action.ability) as AbilityAction


## After the roll (static, so undo and replay keep it): on a success, the
## choice or the one option.
static func on_resolved(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	if not result.is_success():
		return
	var ability: AbilityAction = of_action(state, result.request.action_id)
	var model: ModelState = state.get_model(result.request.actor_id)
	if ability == null or model == null or not model.on_table():
		return
	var options: Array[Vector2i] = ability.options_for(state, model)
	if options.is_empty():
		return
	if options.size() == 1:
		ability.apply_option(state, model, options[0], events)
		return
	var decision: PendingDecision = PendingDecision.new(
		PendingDecision.Kind.OPTION_CHOICE, model.player, "%s: choose its effect." % ability.label
	)
	decision.model_id = model.id
	decision.action_id = result.request.action_id
	decision.options = options
	for option: Vector2i in options:
		decision.option_labels.append(ability.option_label(state, option))
	# Bound to the action, so a model with two such abilities (Treat and God
	# is With Us! both offer (model id, 0)) gets the one it used.
	decision.on_choice = AbilityAction.on_choice.bind(result.request.action_id)
	TurnFlow.ask(state, decision, events)


## Answers the OPTION_CHOICE (static) of the action `p_action_id`.
static func on_choice(state: GameState, option: Vector2i, events: Array[GameEvent], p_action_id: StringName) -> void:
	var model: ModelState = state.get_model(state.turn.active_model_id)
	var ability: AbilityAction = of_action(state, p_action_id)
	if model != null and ability != null:
		ability.apply_option(state, model, option, events)


## Friendly models on the table within `inches` of `model` (edge to edge),
## `model` itself first if `itself`.
static func friends_within(state: GameState, model: ModelState, inches: float, itself: bool) -> Array[ModelState]:
	var result: Array[ModelState] = []
	if itself:
		result.append(model)
	for other: ModelState in state.models:
		if other.id == model.id or other.player != model.player or not other.on_table():
			continue
		if MeleeZone.gap(model, other) <= inches + MeleeZone.EPSILON:
			result.append(other)
	return result

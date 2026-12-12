class_name RiskyFailureReaction
extends RollReaction
## docs/rules/rolls.md: if a risky success roll fails, the rolling model's
## activation ends immediately (once a move under way has finished what it
## must, such as the fall of a failed jump: see Resolution).
## Brief 024 (Talisman): a model with an ability that may keep it going
## (Abilities.risky_failure_saver()) first asks its player (OPTION_CHOICE,
## held as an Interrupt so the roll waits for the answer).

const KEEP: int = 0
const END: int = 1


## Asks whether the ability is used; the roll waits for the answer.
class SaveQuestion:
	extends Interrupt
	var ability_id: StringName = &""

	func copy() -> Resolution:
		var result: SaveQuestion = SaveQuestion.new()
		copy_into(result)
		result.ability_id = ability_id
		return result

	func begin(state: GameState, events: Array[GameEvent]) -> void:
		var model: ModelState = state.get_model(model_id)
		var ability: Ability = AbilityRegistry.standard().get_ability(ability_id)
		var decision: PendingDecision = PendingDecision.new(
			PendingDecision.Kind.OPTION_CHOICE, model.player,
			"Model %d failed a risky roll: use %s (once a game) so its activation does not end?" % [model.id, ability.label]
		)
		decision.model_id = model.id
		decision.options = [Vector2i(model.id, KEEP), Vector2i(model.id, END)] as Array[Vector2i]
		decision.option_labels = PackedStringArray(["Use %s: the activation goes on" % ability.label, "Let the activation end"])
		decision.on_choice = RiskyFailureReaction.on_choice
		TurnFlow.ask(state, decision, events)


func _init() -> void:
	id = &"risky_failure_ends_activation"


func react(state: GameState, result: RollResult, events: Array[GameEvent]) -> void:
	var request: RollRequest = result.request
	if request.kind != RollRequest.Kind.SUCCESS or not result.risky or not result.is_failure():
		return
	if request.actor_id == -1 or request.actor_id != state.turn.active_model_id:
		return
	var model: ModelState = state.get_model(request.actor_id)
	var saver: Ability = Abilities.risky_failure_saver(state, model)
	if saver != null:
		var question: SaveQuestion = SaveQuestion.new()
		question.model_id = model.id
		question.ability_id = saver.id
		Interrupt.push(state, question, events)
		return
	TurnFlow.end_activation_when_done(state, events, "failed risky roll")


## The answer: the ability is used (and spent), or the activation ends as usual.
static func on_choice(state: GameState, option: Vector2i, events: Array[GameEvent]) -> void:
	var question: SaveQuestion = state.interrupts[state.interrupts.size() - 1] as SaveQuestion
	var model: ModelState = state.get_model(option.x)
	if option.y == KEEP:
		AbilityRegistry.standard().get_ability(question.ability_id).use_saving(state, model, events)
	else:
		TurnFlow.end_activation_when_done(state, events, "failed risky roll")
	Interrupt.finish(state, events)
